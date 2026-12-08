import XCTest
@testable import GlanceCore

final class DueFormatterTests: XCTestCase {
    let f = DueFormatter(calendar: T.calendar, locale: Locale(identifier: "en_US"))

    func test_labels() {
        XCTAssertEqual(f.label(T.at("2026-12-08 14:00"), now: T.now), "2:00 PM")
        XCTAssertEqual(f.label(T.at("2026-12-08 14:00"), now: T.now, alwaysShowDay: true), "Today, 2:00 PM")
        XCTAssertEqual(f.label(T.day("2026-12-08"), now: T.now), "Today")
        XCTAssertEqual(f.label(T.day("2026-12-09"), now: T.now), "Tomorrow")
        XCTAssertEqual(f.label(T.at("2026-12-09 06:00"), now: T.now), "Tomorrow, 6:00 AM")
        XCTAssertEqual(f.label(T.day("2026-12-07"), now: T.now), "Yesterday")
        XCTAssertEqual(f.label(T.day("2026-12-11"), now: T.now), "Fri")
        XCTAssertEqual(f.label(T.day("2026-12-25"), now: T.now), "Dec 25")
        XCTAssertEqual(f.label(T.day("2026-12-01"), now: T.now), "Dec 1")
        XCTAssertEqual(f.label(T.day("2027-01-15"), now: T.now), "Jan 15, 2027")
    }
}
