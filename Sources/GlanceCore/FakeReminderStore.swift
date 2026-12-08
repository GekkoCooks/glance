import Foundation

/// In-memory store for tests and previews.
@MainActor
public final class FakeReminderStore: ReminderStoring {
    public var lists: [ReminderList]
    public private(set) var all: [ReminderItem]
    public var defaultListID: String?
    public var authorization: StoreAuthorization = .granted
    public var onChange: (() -> Void)?
    /// When true, every write throws `StoreError.saveFailed`.
    public var failWrites = false
    public var now: () -> Date = Date.init
    private var nextID = 1

    public init(lists: [ReminderList] = [], reminders: [ReminderItem] = [], defaultListID: String? = nil) {
        self.lists = lists
        self.all = reminders
        self.defaultListID = defaultListID
    }

    public var reminders: [ReminderItem] { all.filter { !$0.isCompleted } }
    public var completed: [ReminderItem] { all.filter(\.isCompleted) }

    public func requestAccess() async -> Bool {
        authorization = .granted
        onChange?()
        return true
    }

    public func reload() async { onChange?() }

    public func item(id: String) -> ReminderItem? { all.first { $0.id == id } }

    @discardableResult
    public func add(title: String, listID: String, due: DueDate?, priority: Int) throws -> ReminderItem {
        try checkWritable()
        guard lists.isEmpty || lists.contains(where: { $0.id == listID }) else { throw StoreError.listMissing }
        let item = ReminderItem(id: "fake-\(nextID)", title: title, listID: listID, due: due,
                                isCompleted: false, creationDate: now(), priority: priority)
        nextID += 1
        all.append(item)
        onChange?()
        return item
    }

    public func setCompleted(id: String, _ completed: Bool) throws {
        let date = completed ? now() : nil
        try mutate(id) {
            $0.isCompleted = completed
            $0.completionDate = date
        }
    }
    public func setPriority(id: String, _ priority: Int) throws { try mutate(id) { $0.priority = priority } }
    public func rename(id: String, to title: String) throws { try mutate(id) { $0.title = title } }
    public func setDue(id: String, _ due: DueDate?) throws { try mutate(id) { $0.due = due } }

    public func move(id: String, toList listID: String) throws {
        guard lists.isEmpty || lists.contains(where: { $0.id == listID }) else { throw StoreError.listMissing }
        try mutate(id) { $0.listID = listID }
    }

    public func delete(id: String) throws {
        try checkWritable()
        guard let i = all.firstIndex(where: { $0.id == id }) else { throw StoreError.notFound }
        all.remove(at: i)
        onChange?()
    }

    /// Simulates a change made on another device.
    public func externalUpdate(_ body: (inout [ReminderItem], inout [ReminderList]) -> Void) {
        body(&all, &lists)
        onChange?()
    }

    private func checkWritable() throws {
        if failWrites { throw StoreError.saveFailed }
    }

    private func mutate(_ id: String, _ change: (inout ReminderItem) -> Void) throws {
        try checkWritable()
        guard let i = all.firstIndex(where: { $0.id == id }) else { throw StoreError.notFound }
        change(&all[i])
        onChange?()
    }
}
