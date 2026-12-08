import XCTest
@testable import GlanceCore

final class TaskQueryTests: XCTestCase {
    let cal = T.calendar

    func test_overdueRules() {
        func overdue(_ due: DueDate?) -> Bool {
            TaskQuery.isOverdue(T.item("x", "x", due: due), now: T.now, calendar: cal)
        }
        XCTAssertTrue(overdue(T.day("2026-12-07")))
        XCTAssertFalse(overdue(T.day("2026-12-08")))
        XCTAssertTrue(overdue(T.at("2026-12-08 09:59")))
        XCTAssertFalse(overdue(T.at("2026-12-08 10:01")))
        XCTAssertFalse(overdue(nil))
    }

    func test_today_membershipAndOrder() {
        let items = [
            T.item("dateOnlyToday", "a", due: T.day("2026-12-08")),
            T.item("timedLater", "b", due: T.at("2026-12-08 14:00")),
            T.item("yesterday", "c", list: "long", due: T.day("2026-12-07")),
            T.item("earlierToday", "d", due: T.at("2026-12-08 08:00")),
            T.item("tomorrow", "e", due: T.day("2026-12-09")),
            T.item("undated", "f"),
        ]
        XCTAssertEqual(TaskQuery.today(items, now: T.now, calendar: cal).map(\.id),
                       ["yesterday", "earlierToday", "timedLater", "dateOnlyToday"])
    }

    func test_today_dayBoundary() {
        let items = [
            T.item("lastMinute", "a", due: T.at("2026-12-08 23:59")),
            T.item("midnight", "b", due: T.at("2026-12-09 00:00")),
        ]
        XCTAssertEqual(TaskQuery.today(items, now: T.now, calendar: cal).map(\.id), ["lastMinute"])
    }

    func test_today_dateOnlySortedByCreationThenNilLast() {
        let items = [
            T.item("late", "b", due: T.day("2026-12-08"), created: "2026-12-05 09:00"),
            T.item("none", "a", due: T.day("2026-12-08"), created: nil),
            T.item("early", "z", due: T.day("2026-12-08"), created: "2026-12-01 09:00"),
        ]
        XCTAssertEqual(TaskQuery.today(items, now: T.now, calendar: cal).map(\.id), ["early", "late", "none"])
    }

    func test_list_filtersAndOrders() {
        let items = [
            T.item("u2", "a", list: "long", created: "2026-12-03 09:00"),
            T.item("timed", "b", list: "long", due: T.at("2026-12-10 09:00")),
            T.item("u1", "c", list: "long", created: "2026-12-02 09:00"),
            T.item("dateOnly", "d", list: "long", due: T.day("2026-12-10")),
            T.item("soon", "e", list: "long", due: T.day("2026-12-09")),
            T.item("other", "f", list: "inbox", due: T.day("2026-12-08")),
        ]
        XCTAssertEqual(TaskQuery.list("long", items).map(\.id), ["soon", "dateOnly", "timed", "u1", "u2"])
    }
}
