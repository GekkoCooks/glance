import Combine
import Foundation

public enum Tab: Hashable, Sendable {
    case today
    case list(String)
}

public enum PanelFocus: Equatable, Sendable {
    case input, list, editing
}

public enum DuePreset: Sendable {
    case today, tomorrow, nextWeek, none
}

public struct TabInfo: Identifiable, Equatable, Sendable {
    public var tab: Tab
    public var title: String
    public var badge: Int?
    public var id: Tab { tab }
}

public struct TaskRow: Identifiable, Equatable, Sendable {
    public var item: ReminderItem
    public var label: String?
    public var isOverdue: Bool
    public var listColorHex: String
    public var id: String { item.id }
    public var isCompleted: Bool { item.isCompleted }
}

/// All panel state and behaviour. Views render it; the app shell forwards keys and window events to it.
@MainActor
public final class PanelViewModel: ObservableObject {
    public let store: any ReminderStoring
    public let settings: AppSettings
    public let undoManager = UndoManager()
    let parser: DateParser
    let formatter: DueFormatter
    let scheduler: any Scheduling
    let clock: () -> Date
    var calendar: Calendar { parser.calendar }

    @Published public var selectedTab: Tab = .today
    @Published public var inputText = ""
    @Published public var focus: PanelFocus = .input
    /// Bumped whenever the view should re-apply `focus` to its text fields.
    @Published public internal(set) var focusRequest = 0
    @Published public var selectedID: String?
    @Published public internal(set) var editingID: String?
    @Published public var editText = ""
    @Published public var datePickerID: String?
    @Published public internal(set) var errorMessage: String?
    /// Items checked off in the last 2 s, still shown (checked) until they fade.
    @Published var recentlyCompleted: [String: ReminderItem] = [:]
    var completionTokens: [String: Int] = [:]
    var tokenCounter = 0
    private var errorToken = 0
    private var settingsObserver: AnyCancellable?

    /// Called when the panel should hide (Esc).
    public var onRequestHide: (() -> Void)?

    public init(store: any ReminderStoring, settings: AppSettings,
                calendar: Calendar = .autoupdatingCurrent, locale: Locale = .autoupdatingCurrent,
                scheduler: any Scheduling = MainQueueScheduler(), clock: @escaping () -> Date = Date.init) {
        self.store = store
        self.settings = settings
        self.parser = DateParser(calendar: calendar)
        self.formatter = DueFormatter(calendar: calendar, locale: locale)
        self.scheduler = scheduler
        self.clock = clock
        undoManager.groupsByEvent = false
        store.onChange = { [weak self] in self?.storeDidChange() }
        settingsObserver = settings.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
    }

    // MARK: - Derived state

    public var authorization: StoreAuthorization { store.authorization }
    public var allLists: [ReminderList] { store.lists }
    public var moveTargets: [ReminderList] { store.lists.filter(\.isWritable) }

    public var todayCount: Int {
        TaskQuery.today(store.reminders.filter { recentlyCompleted[$0.id] == nil }, now: clock(), calendar: calendar).count
    }

    public var overdueCount: Int {
        let now = clock()
        return store.reminders.filter {
            recentlyCompleted[$0.id] == nil && TaskQuery.isOverdue($0, now: now, calendar: calendar)
        }.count
    }

    public var hasOverdue: Bool { overdueCount > 0 }

    /// Text for the gecko's hover bubble.
    public var geckoHeadline: String {
        let n = todayCount
        return n == 0 ? "All clear today" : "\(n) left today"
    }

    public var geckoDetail: String? {
        let n = overdueCount
        return n == 0 ? nil : "\(n) overdue"
    }

    public var tabs: [TabInfo] {
        var result = [TabInfo(tab: .today, title: "Today", badge: todayCount)]
        for id in settings.tabListIDs {
            if let list = store.lists.first(where: { $0.id == id }) {
                result.append(TabInfo(tab: .list(id), title: list.title, badge: nil))
            }
        }
        return result
    }

    /// `selectedTab`, or Today if that tab no longer exists.
    public var currentTab: Tab {
        tabs.contains(where: { $0.tab == selectedTab }) ? selectedTab : .today
    }

    public var rows: [TaskRow] {
        let now = clock()
        let live = store.reminders.filter { recentlyCompleted[$0.id] == nil }
        let items = live + Array(recentlyCompleted.values)
        let tab = currentTab
        let ordered: [ReminderItem]
        switch tab {
        case .today: ordered = TaskQuery.today(items, now: now, calendar: calendar)
        case .list(let id): ordered = TaskQuery.list(id, items)
        }
        return ordered.map { row(for: $0, tab: tab, now: now) }
    }

    public var currentListIsWritable: Bool { targetListID(for: currentTab) != nil }

    public var inputPreview: String? {
        let text = inputText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, let due = parser.parse(text, now: clock()).due else { return nil }
        return formatter.label(due, now: clock(), alwaysShowDay: true)
    }

    // MARK: - Actions

    public func selectTab(_ tab: Tab) {
        guard tabs.contains(where: { $0.tab == tab }) else { return }
        if editingID != nil { endEdit() }
        selectedTab = tab
        selectedID = nil
        if focus == .list { requestInputFocus() }
    }

    public func submitInput(verbatim: Bool = false) {
        let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let listID = targetListID(for: currentTab) else { return }
        let now = clock()
        var parsed = verbatim ? ParsedInput(title: text, due: nil) : parser.parse(text, now: now)
        guard !parsed.title.isEmpty else { return }
        if parsed.due == nil, currentTab == .today { parsed.due = .day(now, calendar: calendar) }
        do {
            let added = try store.add(title: parsed.title, listID: listID, due: parsed.due)
            inputText = ""
            registerUndo("Add") { $0.deleteItem(id: added.id) }
        } catch {
            report(error)
        }
    }

    public func requestInputFocus() {
        focus = .input
        focusRequest += 1
    }

    public func panelDidShow() {
        if editingID != nil { endEdit() }
        selectedID = nil
        datePickerID = nil
        requestInputFocus()
        if store.authorization == .granted {
            Task { await store.reload() }
        }
    }

    public func requestAccess() {
        Task { [weak self] in
            guard let self else { return }
            if await self.store.requestAccess() { await self.store.reload() }
            self.objectWillChange.send()
        }
    }

    /// Call on midnight, wake and time-zone changes, and once a minute.
    public func refreshClock() {
        objectWillChange.send()
    }

    // MARK: - Internals shared with extensions

    func item(_ id: String) -> ReminderItem? {
        recentlyCompleted[id] ?? store.item(id: id)
    }

    func report(_ error: Error) {
        errorMessage = (error as? LocalizedError)?.errorDescription ?? StoreError.saveFailed.message
        errorToken += 1
        let token = errorToken
        scheduler.after(4) { [weak self] in
            guard let self, self.errorToken == token else { return }
            self.errorMessage = nil
        }
    }

    func registerUndo(_ name: String, _ action: @escaping (PanelViewModel) -> Void) {
        undoManager.beginUndoGrouping()
        undoManager.registerUndo(withTarget: self) { target in
            MainActor.assumeIsolated { action(target) }
        }
        undoManager.setActionName(name)
        undoManager.endUndoGrouping()
    }

    func endEdit() {
        editingID = nil
        editText = ""
        focus = .list
        focusRequest += 1
    }

    private func storeDidChange() {
        objectWillChange.send()
        if !tabs.contains(where: { $0.tab == selectedTab }) { selectedTab = .today }
        if let id = editingID, item(id) == nil { endEdit() }
        if let id = selectedID, !rows.contains(where: { $0.id == id }) { selectedID = nil }
    }

    private func targetListID(for tab: Tab) -> String? {
        switch tab {
        case .list(let id):
            return store.lists.first { $0.id == id && $0.isWritable }?.id
        case .today:
            if let d = store.defaultListID, store.lists.contains(where: { $0.id == d && $0.isWritable }) { return d }
            return store.lists.first { $0.isWritable }?.id
        }
    }

    private func row(for item: ReminderItem, tab: Tab, now: Date) -> TaskRow {
        let overdue = !item.isCompleted && TaskQuery.isOverdue(item, now: now, calendar: calendar)
        var label: String?
        if let due = item.due {
            if tab == .today {
                if overdue { label = "overdue" } else if due.hasTime { label = formatter.label(due, now: now) }
            } else {
                label = formatter.label(due, now: now)
            }
        }
        let color = store.lists.first { $0.id == item.listID }?.colorHex ?? "#8E8E93"
        return TaskRow(item: item, label: label, isOverdue: overdue, listColorHex: color)
    }
}
