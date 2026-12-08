import Foundation

public enum StoreAuthorization: Equatable, Sendable {
    case notDetermined, granted, denied
}

public struct StoreError: Error, Equatable, LocalizedError {
    public var message: String
    public init(message: String) { self.message = message }
    public var errorDescription: String? { message }

    public static let saveFailed = StoreError(message: "Couldn't save to Reminders.")
    public static let notFound = StoreError(message: "That reminder no longer exists.")
    public static let listMissing = StoreError(message: "That list no longer exists.")
}

/// The only way the app talks to Reminders. `reminders` holds incomplete reminders only;
/// `completed` holds reminders completed recently (at least since the start of today);
/// `item(id:)` also finds completed ones. Every successful write calls `onChange`.
@MainActor
public protocol ReminderStoring: AnyObject {
    var lists: [ReminderList] { get }
    var reminders: [ReminderItem] { get }
    var completed: [ReminderItem] { get }
    var defaultListID: String? { get }
    var authorization: StoreAuthorization { get }
    var onChange: (() -> Void)? { get set }

    func requestAccess() async -> Bool
    func reload() async
    func item(id: String) -> ReminderItem?
    @discardableResult func add(title: String, listID: String, due: DueDate?, priority: Int) throws -> ReminderItem
    func setCompleted(id: String, _ completed: Bool) throws
    func rename(id: String, to title: String) throws
    func setDue(id: String, _ due: DueDate?) throws
    func setPriority(id: String, _ priority: Int) throws
    func move(id: String, toList listID: String) throws
    func delete(id: String) throws
}

extension ReminderStoring {
    @discardableResult
    public func add(title: String, listID: String, due: DueDate?) throws -> ReminderItem {
        try add(title: title, listID: listID, due: due, priority: 0)
    }
}
