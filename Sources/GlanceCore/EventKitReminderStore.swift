import AppKit
import EventKit

/// Reminders via EventKit. Holds a cache of incomplete reminders that it refreshes on every
/// EKEventStoreChanged notification (coalesced) and updates immediately after its own writes.
@MainActor
public final class EventKitReminderStore: ReminderStoring {
    private let store = EKEventStore()
    public private(set) var lists: [ReminderList] = []
    public private(set) var reminders: [ReminderItem] = []
    public private(set) var completed: [ReminderItem] = []
    public var onChange: (() -> Void)?
    private var reloadScheduled = false
    private var observer: NSObjectProtocol?

    public init() {
        observer = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store,
                                                          queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.scheduleReload() }
        }
    }

    public var authorization: StoreAuthorization {
        switch EKEventStore.authorizationStatus(for: .reminder) {
        case .fullAccess: return .granted
        case .notDetermined: return .notDetermined
        default: return .denied
        }
    }

    public var defaultListID: String? {
        store.defaultCalendarForNewReminders()?.calendarIdentifier
    }

    public func requestAccess() async -> Bool {
        do { return try await store.requestFullAccessToReminders() } catch { return false }
    }

    public func reload() async {
        guard authorization == .granted else {
            lists = []
            reminders = []
            completed = []
            onChange?()
            return
        }
        lists = store.calendars(for: .reminder)
            .map(Self.list(from:))
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
        reminders = await fetch(predicate)
        let startOfToday = Calendar.autoupdatingCurrent.startOfDay(for: Date())
        completed = await fetch(store.predicateForCompletedReminders(withCompletionDateStarting: startOfToday,
                                                                     ending: nil, calendars: nil))
        onChange?()
    }

    public func item(id: String) -> ReminderItem? {
        reminder(id).map(Self.item(from:))
    }

    @discardableResult
    public func add(title: String, listID: String, due: DueDate?, priority: Int) throws -> ReminderItem {
        guard let calendar = store.calendar(withIdentifier: listID) else { throw StoreError.listMissing }
        let r = EKReminder(eventStore: store)
        r.title = title
        r.calendar = calendar
        r.priority = priority
        apply(due, to: r)
        try save(r)
        return Self.item(from: r)
    }

    public func setCompleted(id: String, _ completed: Bool) throws {
        let r = try require(id)
        r.isCompleted = completed
        try save(r)
    }

    public func rename(id: String, to title: String) throws {
        let r = try require(id)
        r.title = title
        try save(r)
    }

    public func setDue(id: String, _ due: DueDate?) throws {
        let r = try require(id)
        apply(due, to: r)
        try save(r)
    }

    public func setPriority(id: String, _ priority: Int) throws {
        let r = try require(id)
        r.priority = priority
        try save(r)
    }

    public func move(id: String, toList listID: String) throws {
        let r = try require(id)
        guard let calendar = store.calendar(withIdentifier: listID) else { throw StoreError.listMissing }
        r.calendar = calendar
        try save(r)
    }

    public func delete(id: String) throws {
        let r = try require(id)
        do { try store.remove(r, commit: true) } catch { throw StoreError.saveFailed }
        reminders.removeAll { $0.id == id }
        completed.removeAll { $0.id == id }
        onChange?()
        scheduleReload()
    }

    // MARK: - Helpers

    private func reminder(_ id: String) -> EKReminder? {
        store.calendarItem(withIdentifier: id) as? EKReminder
    }

    private func require(_ id: String) throws -> EKReminder {
        guard let r = reminder(id) else { throw StoreError.notFound }
        return r
    }

    /// Sets the due date and keeps a matching alarm so timed reminders still notify.
    private func apply(_ due: DueDate?, to r: EKReminder) {
        r.dueDateComponents = due.map { DueDateComponents.components(from: $0) }
        for alarm in r.alarms ?? [] where alarm.absoluteDate != nil {
            r.removeAlarm(alarm)
        }
        if let due, due.hasTime {
            r.addAlarm(EKAlarm(absoluteDate: due.date))
        }
    }

    private func save(_ r: EKReminder) throws {
        do {
            try store.save(r, commit: true)
        } catch {
            r.rollback()
            throw StoreError.saveFailed
        }
        let item = Self.item(from: r)
        reminders.removeAll { $0.id == item.id }
        completed.removeAll { $0.id == item.id }
        if item.isCompleted { completed.append(item) } else { reminders.append(item) }
        onChange?()
        scheduleReload()
    }

    private func fetch(_ predicate: NSPredicate) async -> [ReminderItem] {
        await withCheckedContinuation { (cont: CheckedContinuation<[ReminderItem], Never>) in
            store.fetchReminders(matching: predicate) { result in
                cont.resume(returning: (result ?? []).map(Self.item(from:)))
            }
        }
    }

    private func scheduleReload() {
        guard !reloadScheduled else { return }
        reloadScheduled = true
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard let self else { return }
            self.reloadScheduled = false
            await self.reload()
        }
    }

    nonisolated static func item(from r: EKReminder) -> ReminderItem {
        ReminderItem(id: r.calendarItemIdentifier,
                     title: r.title ?? "",
                     listID: r.calendar?.calendarIdentifier ?? "",
                     due: DueDateComponents.due(from: r.dueDateComponents),
                     isCompleted: r.isCompleted,
                     creationDate: r.creationDate,
                     priority: r.priority,
                     notes: r.notes,
                     url: r.url,
                     isRecurring: r.hasRecurrenceRules,
                     completionDate: r.completionDate)
    }

    static func list(from c: EKCalendar) -> ReminderList {
        ReminderList(id: c.calendarIdentifier, title: c.title, colorHex: hex(c.cgColor),
                     isWritable: c.allowsContentModifications)
    }

    static func hex(_ cg: CGColor?) -> String {
        guard let cg, let c = NSColor(cgColor: cg)?.usingColorSpace(.sRGB) else { return "#8E8E93" }
        return String(format: "#%02X%02X%02X",
                      Int((c.redComponent * 255).rounded()),
                      Int((c.greenComponent * 255).rounded()),
                      Int((c.blueComponent * 255).rounded()))
    }
}
