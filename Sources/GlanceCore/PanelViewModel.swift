import Combine
import Foundation

public enum Tab: Hashable, Sendable {
    case today
    case upcoming
    case list(String)
}

public enum PanelFocus: Equatable, Sendable {
    case input, list, editing
}

public enum DuePreset: Sendable, Equatable {
    case today, tomorrow, nextWeek, none
    case inAnHour, thisEvening, thisWeekend
}

public struct TabInfo: Identifiable, Equatable, Sendable {
    public var tab: Tab
    public var title: String
    public var badge: Int?
    /// The list's color, for list tabs.
    public var colorHex: String?
    public var id: Tab { tab }
}

public struct TaskRow: Identifiable, Equatable, Sendable {
    public var item: ReminderItem
    public var label: String?
    public var isOverdue: Bool
    public var listColorHex: String
    public var id: String { item.id }
    public var isCompleted: Bool { item.isCompleted }
    public var priorityMark: String? { Priority.mark(item.priority) }
    public var hasNotes: Bool { item.hasNotes }
}

/// A run of rows under an optional heading ("Tomorrow", "No date").
public struct TaskSection: Identifiable, Equatable, Sendable {
    public var id: String
    public var title: String?
    public var detail: String?
    public var rows: [TaskRow]
}

/// What the add field will do with the current text, shown as chips under it.
public struct InputChips: Equatable, Sendable {
    public var dueLabel: String?
    public var dueIsParsed: Bool
    public var listTitle: String
    public var listColorHex: String
    public var listIsParsed: Bool
    public var unknownList: String?
    public var priority: Int
    public var showsSkipHint: Bool

    public init(dueLabel: String?, dueIsParsed: Bool, listTitle: String, listColorHex: String, listIsParsed: Bool,
                unknownList: String?, priority: Int, showsSkipHint: Bool) {
        self.dueLabel = dueLabel
        self.dueIsParsed = dueIsParsed
        self.listTitle = listTitle
        self.listColorHex = listColorHex
        self.listIsParsed = listIsParsed
        self.unknownList = unknownList
        self.priority = priority
        self.showsSkipHint = showsSkipHint
    }
}

/// Today's progress: tasks completed today and tasks still due today.
public struct DayProgress: Equatable, Sendable {
    public var done: Int
    public var left: Int
    public init(done: Int, left: Int) {
        self.done = done
        self.left = left
    }
    public var total: Int { done + left }
    public var fraction: Double { total == 0 ? 0 : Double(done) / Double(total) }
}

/// A short message at the bottom of the panel, optionally with one action (Undo, Retry, Show).
public struct Toast: Equatable, Identifiable, Sendable {
    public var id: Int
    public var message: String
    public var actionTitle: String?
    public var isError: Bool

    public init(id: Int, message: String, actionTitle: String?, isError: Bool) {
        self.id = id
        self.message = message
        self.actionTitle = actionTitle
        self.isError = isError
    }
}

/// All panel state and behaviour. Views render it; the app shell forwards keys and window events to it.
@MainActor
public final class PanelViewModel: ObservableObject {
    public let store: any ReminderStoring
    public let settings: AppSettings
    public let undoManager = UndoManager()
    let parser: DateParser
    let inputParser: InputParser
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
    /// The row whose reschedule strip is open, and the highlighted option in it.
    @Published public internal(set) var rescheduleID: String?
    @Published public var rescheduleIndex = 0
    /// The row whose notes are expanded.
    @Published public var peekID: String?
    /// Whether the Done today drawer is open.
    @Published public var doneOpen = false {
        didSet {
            if !doneOpen, let id = selectedID, !rows.contains(where: { $0.id == id }) { selectedID = nil }
        }
    }
    @Published public internal(set) var toast: Toast?
    /// Items checked off moments ago, still shown (checked) in the list until they collapse into Done today.
    @Published var recentlyCompleted: [String: ReminderItem] = [:]
    var completionTokens: [String: Int] = [:]
    var tokenCounter = 0
    var toastAction: (() -> Void)?
    var toastCounter = 0
    private var errorToken = 0
    private var settingsObserver: AnyCancellable?

    /// Called when the panel should tuck away (Esc, ⌘M, the corner button).
    public var onRequestHide: (() -> Void)?

    public init(store: any ReminderStoring, settings: AppSettings,
                calendar: Calendar = .autoupdatingCurrent, locale: Locale = .autoupdatingCurrent,
                scheduler: any Scheduling = MainQueueScheduler(), clock: @escaping () -> Date = Date.init) {
        self.store = store
        self.settings = settings
        self.parser = DateParser(calendar: calendar)
        self.inputParser = InputParser(calendar: calendar)
        self.formatter = DueFormatter(calendar: calendar, locale: locale)
        self.scheduler = scheduler
        self.clock = clock
        undoManager.groupsByEvent = false
        store.onChange = { [weak self] in self?.storeDidChange() }
        settingsObserver = settings.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.settingsDidChange() } }
        }
    }

    // MARK: - Derived state

    public var authorization: StoreAuthorization { store.authorization }
    public var allLists: [ReminderList] { store.lists }
    public var moveTargets: [ReminderList] { store.lists.filter(\.isWritable) }

    /// Incomplete reminders, without the ones being checked off right now.
    var liveItems: [ReminderItem] { store.reminders.filter { recentlyCompleted[$0.id] == nil } }
    var startOfToday: Date { calendar.startOfDay(for: clock()) }

    public var todayCount: Int {
        TaskQuery.today(liveItems, now: clock(), calendar: calendar).count
    }

    public var upcomingCount: Int {
        TaskQuery.upcoming(liveItems, now: clock(), calendar: calendar).count
    }

    public var tomorrowCount: Int {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday)!
        return liveItems.filter { $0.due.map { calendar.isDate($0.date, inSameDayAs: tomorrow) } ?? false }.count
    }

    public var overdueCount: Int {
        let now = clock()
        return liveItems.filter { TaskQuery.isOverdue($0, now: now, calendar: calendar) }.count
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

    public var progress: DayProgress {
        let start = startOfToday
        let done = store.completed.filter { ($0.completionDate ?? .distantPast) >= start }.count
        return DayProgress(done: done, left: todayCount)
    }

    public var tabs: [TabInfo] {
        var result = [TabInfo(tab: .today, title: "Today", badge: todayCount)]
        if settings.showUpcoming {
            result.append(TabInfo(tab: .upcoming, title: "Upcoming", badge: upcomingCount))
        }
        for id in settings.tabListIDs {
            if let list = store.lists.first(where: { $0.id == id }) {
                result.append(TabInfo(tab: .list(id), title: list.title, badge: nil, colorHex: list.colorHex))
            }
        }
        return result
    }

    /// `selectedTab`, or Today if that tab no longer exists.
    public var currentTab: Tab {
        tabs.contains(where: { $0.tab == selectedTab }) ? selectedTab : .today
    }

    public var sections: [TaskSection] {
        let now = clock()
        let items = liveItems + Array(recentlyCompleted.values)
        let tab = currentTab
        func rows(_ list: [ReminderItem]) -> [TaskRow] { list.map { row(for: $0, tab: tab, now: now) } }
        switch tab {
        case .today:
            let today = rows(TaskQuery.today(items, now: now, calendar: calendar))
            return today.isEmpty ? [] : [TaskSection(id: "today", title: nil, detail: nil, rows: today)]
        case .upcoming:
            var result: [TaskSection] = []
            for item in TaskQuery.upcoming(items, now: now, calendar: calendar) {
                let day = calendar.startOfDay(for: item.due!.date)
                let id = "day-\(Int(day.timeIntervalSince1970))"
                if result.last?.id != id {
                    result.append(TaskSection(id: id, title: formatter.dayHeading(day, now: now),
                                              detail: formatter.format(day, template: "MMMd"), rows: []))
                }
                result[result.count - 1].rows.append(row(for: item, tab: tab, now: now))
            }
            return result
        case .list(let id):
            let ordered = TaskQuery.list(id, items)
            let dated = rows(ordered.filter { $0.due != nil })
            let undated = rows(ordered.filter { $0.due == nil })
            var result: [TaskSection] = []
            if !dated.isEmpty { result.append(TaskSection(id: "dated", title: nil, detail: nil, rows: dated)) }
            if !undated.isEmpty {
                result.append(TaskSection(id: "undated", title: dated.isEmpty ? nil : "No date", detail: nil, rows: undated))
            }
            return result
        }
    }

    public var rows: [TaskRow] { sections.flatMap(\.rows) }

    /// Tasks completed today, newest first: all lists on Today, one list on a list tab, none on Upcoming.
    public var doneToday: [TaskRow] {
        let tab = currentTab
        if tab == .upcoming { return [] }
        let start = startOfToday
        return store.completed.filter { item in
            guard let done = item.completionDate, done >= start, recentlyCompleted[item.id] == nil else { return false }
            if case .list(let id) = tab { return item.listID == id }
            return true
        }
        .sorted { ($0.completionDate!, $0.id) > ($1.completionDate!, $1.id) }
        .map { TaskRow(item: $0, label: nil, isOverdue: false, listColorHex: color(of: $0.listID)) }
    }

    /// Rows the arrow keys move through: the list, then Done today when it is open.
    var navigableIDs: [String] {
        rows.map(\.id) + (doneOpen ? doneToday.map(\.id) : [])
    }

    public var currentListIsWritable: Bool { targetListID(for: currentTab) != nil }

    public var inputPlaceholder: String {
        switch currentTab {
        case .today: return "Add to Today"
        case .upcoming: return "Add for tomorrow"
        case .list(let id):
            guard let list = store.lists.first(where: { $0.id == id }), list.isWritable else { return "This list is read-only" }
            return "Add to \(list.title)"
        }
    }

    public var inputChips: InputChips? {
        let text = inputText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return nil }
        let now = clock()
        let parsed = inputParser.parse(text, now: now, lists: store.lists)
        guard let listID = parsed.listID ?? targetListID(for: currentTab),
              let list = store.lists.first(where: { $0.id == listID }) else { return nil }
        let due = parsed.due ?? defaultDue(for: currentTab, now: now)
        return InputChips(dueLabel: due.map { formatter.label($0, now: now, alwaysShowDay: true) },
                          dueIsParsed: parsed.due != nil, listTitle: list.title, listColorHex: list.colorHex,
                          listIsParsed: parsed.listID != nil, unknownList: parsed.unknownList,
                          priority: parsed.priority, showsSkipHint: parsed.due != nil)
    }

    /// Lists matching a `#partial` at the end of the field being typed in.
    public var listSuggestions: [ReminderList] {
        let text = focus == .editing ? editText : inputText
        guard let query = InputParser.listQuery(in: text) else { return [] }
        return Array(InputParser.lists(matching: query, in: store.lists).prefix(5))
    }

    // MARK: - Actions

    public func selectTab(_ tab: Tab) {
        guard tabs.contains(where: { $0.tab == tab }) else { return }
        if editingID != nil { endEdit() }
        rescheduleID = nil
        peekID = nil
        selectedTab = tab
        selectedID = nil
        if focus == .list { requestInputFocus() }
    }

    /// The empty Today state's "Show tomorrow" button.
    public func showTomorrow() {
        if settings.showUpcoming { selectTab(.upcoming) }
    }

    public func submitInput(verbatim: Bool = false) {
        let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let now = clock()
        let parsed = inputParser.parse(text, now: now, lists: store.lists, verbatim: verbatim)
        guard !parsed.title.isEmpty, let listID = parsed.listID ?? targetListID(for: currentTab) else { return }
        let due = parsed.due ?? defaultDue(for: currentTab, now: now)
        do {
            let added = try store.add(title: parsed.title, listID: listID, due: due, priority: parsed.priority)
            inputText = ""
            registerUndo("Add") { $0.deleteItem(id: added.id, announce: false) }
            announceAdd(added, filedElsewhere: parsed.listID != nil)
        } catch {
            report(error)
        }
    }

    /// Replaces the trailing `#partial` with the first (or given) suggestion.
    @discardableResult
    public func completeListSuggestion(_ list: ReminderList? = nil) -> Bool {
        guard let list = list ?? listSuggestions.first else { return false }
        func complete(_ text: String) -> String {
            guard let hash = text.lastIndex(of: "#") else { return text }
            return String(text[..<hash]) + "#" + InputParser.slug(list.title) + " "
        }
        if focus == .editing { editText = complete(editText) } else { inputText = complete(inputText) }
        return true
    }

    public func requestInputFocus() {
        focus = .input
        focusRequest += 1
    }

    public func panelDidShow() {
        if editingID != nil { endEdit() }
        selectedID = nil
        datePickerID = nil
        rescheduleID = nil
        peekID = nil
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

    // MARK: - Toasts

    public func performToastAction() {
        let action = toastAction
        dismissToast()
        action?()
    }

    public func dismissToast() {
        toast = nil
        toastAction = nil
    }

    func showToast(_ message: String, action: String? = nil, isError: Bool = false, _ handler: (() -> Void)? = nil) {
        toastCounter += 1
        let id = toastCounter
        toast = Toast(id: id, message: message, actionTitle: handler == nil ? nil : action, isError: isError)
        toastAction = handler
        scheduler.after(isError ? 5 : 4) { [weak self] in
            guard let self, self.toast?.id == id else { return }
            self.dismissToast()
        }
    }

    // MARK: - Internals shared with extensions

    func item(_ id: String) -> ReminderItem? {
        recentlyCompleted[id] ?? store.item(id: id)
    }

    func listTitle(_ id: String) -> String {
        store.lists.first { $0.id == id }?.title ?? "Reminders"
    }

    func color(of listID: String) -> String {
        store.lists.first { $0.id == listID }?.colorHex ?? "#8E8E93"
    }

    func report(_ error: Error, retry: (() -> Void)? = nil) {
        let message = (error as? LocalizedError)?.errorDescription ?? StoreError.saveFailed.message
        errorMessage = message
        errorToken += 1
        let token = errorToken
        scheduler.after(4) { [weak self] in
            guard let self, self.errorToken == token else { return }
            self.errorMessage = nil
        }
        showToast(message, action: "Retry", isError: true, retry)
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
        if let id = selectedID, !navigableIDs.contains(id) { selectedID = nil }
        if let id = rescheduleID, item(id) == nil { rescheduleID = nil }
        if let id = peekID, item(id) == nil { peekID = nil }
    }

    private func settingsDidChange() {
        if !tabs.contains(where: { $0.tab == selectedTab }) { selectedTab = .today }
    }

    private func announceAdd(_ added: ReminderItem, filedElsewhere: Bool) {
        let visibleHere = rows.contains { $0.id == added.id }
        guard !visibleHere || filedElsewhere else { return }
        var message = "Added to \(listTitle(added.listID))"
        if let due = added.due { message += ", " + formatter.label(due, now: clock(), alwaysShowDay: true) }
        if !visibleHere, let tab = tab(showing: added) {
            showToast(message, action: "Show") { [weak self] in
                self?.selectTab(tab)
                self?.select(id: added.id)
            }
        } else {
            showToast(message, action: "Undo") { [weak self] in self?.undo() }
        }
    }

    /// The tab that would show `item`: its list's tab first, then Today or Upcoming.
    private func tab(showing item: ReminderItem) -> Tab? {
        let available = tabs.map(\.tab)
        if available.contains(.list(item.listID)) { return .list(item.listID) }
        let now = clock()
        if !TaskQuery.today([item], now: now, calendar: calendar).isEmpty { return .today }
        if available.contains(.upcoming), !TaskQuery.upcoming([item], now: now, calendar: calendar).isEmpty { return .upcoming }
        return nil
    }

    func defaultDue(for tab: Tab, now: Date) -> DueDate? {
        switch tab {
        case .today: return .day(now, calendar: calendar)
        case .upcoming: return .day(calendar.date(byAdding: .day, value: 1, to: now)!, calendar: calendar)
        case .list: return nil
        }
    }

    private func targetListID(for tab: Tab) -> String? {
        switch tab {
        case .list(let id):
            return store.lists.first { $0.id == id && $0.isWritable }?.id
        case .today, .upcoming:
            if let d = store.defaultListID, store.lists.contains(where: { $0.id == d && $0.isWritable }) { return d }
            return store.lists.first { $0.isWritable }?.id
        }
    }

    private func row(for item: ReminderItem, tab: Tab, now: Date) -> TaskRow {
        let overdue = !item.isCompleted && TaskQuery.isOverdue(item, now: now, calendar: calendar)
        var label: String?
        if let due = item.due {
            switch tab {
            case .today: if overdue || due.hasTime { label = formatter.label(due, now: now) }
            case .upcoming: label = due.hasTime ? formatter.time(due.date) : nil
            case .list: label = formatter.label(due, now: now)
            }
        }
        return TaskRow(item: item, label: label, isOverdue: overdue, listColorHex: color(of: item.listID))
    }
}
