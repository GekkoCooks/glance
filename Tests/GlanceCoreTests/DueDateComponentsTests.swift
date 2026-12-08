import XCTest
@testable import GlanceCore

final class DueDateComponentsTests: XCTestCase {
    let cal = T.calendar

    func test_roundTripTimed() {
        let due = T.at("2026-12-09 06:30")
        let c = DueDateComponents.components(from: due, calendar: cal)
        XCTAssertEqual(c.hour, 6)
        XCTAssertEqual(c.minute, 30)
        XCTAssertEqual(DueDateComponents.due(from: c, calendar: cal), due)
    }

    func test_roundTripDateOnly() {
        let due = T.day("2026-12-09")
        let c = DueDateComponents.components(from: due, calendar: cal)
        XCTAssertNil(c.hour)
        XCTAssertEqual(DueDateComponents.due(from: c, calendar: cal), due)
    }

    func test_componentsInAnotherTimeZone() {
        var c = DateComponents(year: 2026, month: 12, day: 9, hour: 9, minute: 0)
        c.timeZone = TimeZone(identifier: "America/New_York")
        XCTAssertEqual(DueDateComponents.due(from: c, calendar: cal), T.at("2026-12-09 14:00"))
    }

    func test_missingOrIncomplete() {
        XCTAssertNil(DueDateComponents.due(from: nil, calendar: cal))
        XCTAssertNil(DueDateComponents.due(from: DateComponents(year: 2026, month: 12), calendar: cal))
    }
}
