import XCTest
@testable import GlanceCore

@MainActor
final class FakeReminderStoreTests: XCTestCase {
    func test_addAssignsIDAndCreationDate_andNotifies() throws {
        let store = FakeReminderStore(lists: [ReminderList(id: "inbox", title: "Inbox")])
        store.now = { T.now }
        var changes = 0
        store.onChange = { changes += 1 }
        let item = try store.add(title: "Milk", listID: "inbox", due: nil)
        XCTAssertEqual(item.creationDate, T.now)
        XCTAssertEqual(store.reminders.map(\.id), [item.id])
        XCTAssertEqual(changes, 1)
    }

    func test_completedItemsLeaveRemindersButRemainLookupable() throws {
        let store = FakeReminderStore(lists: [], reminders: [T.item("a", "A")])
        try store.setCompleted(id: "a", true)
        XCTAssertTrue(store.reminders.isEmpty)
        XCTAssertEqual(store.item(id: "a")?.isCompleted, true)
    }

    func test_failWritesThrowsAndChangesNothing() {
        let store = FakeReminderStore(lists: [], reminders: [T.item("a", "A")])
        store.failWrites = true
        XCTAssertThrowsError(try store.rename(id: "a", to: "B")) { XCTAssertEqual($0 as? StoreError, .saveFailed) }
        XCTAssertEqual(store.item(id: "a")?.title, "A")
    }

    func test_missingIDThrowsNotFound() {
        let store = FakeReminderStore()
        XCTAssertThrowsError(try store.delete(id: "nope")) { XCTAssertEqual($0 as? StoreError, .notFound) }
    }
}
