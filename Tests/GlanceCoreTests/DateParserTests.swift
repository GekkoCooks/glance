import XCTest
@testable import GlanceCore

/// `T.now` is Tuesday 2026-12-08 10:00 UTC.
final class DateParserTests: XCTestCase {
    let parser = DateParser(calendar: T.calendar)

    func check(_ input: String, _ title: String, _ due: DueDate?, now: Date = T.now,
               file: StaticString = #filePath, line: UInt = #line) {
        let r = parser.parse(input, now: now)
        XCTAssertEqual(r.title, title, "title for \"\(input)\"", file: file, line: line)
        XCTAssertEqual(r.due, due, "due for \"\(input)\"", file: file, line: line)
    }

    func test_noDate() {
        check("buy milk", "buy milk", nil)
        check("read 1984", "read 1984", nil)
        check("buy 2 apples", "buy 2 apples", nil)
    }

    func test_relativeDays() {
        check("submit essay tomorrow", "submit essay", T.day("2026-12-09"))
        check("pay rent today", "pay rent", T.day("2026-12-08"))
        check("call tmrw", "call", T.day("2026-12-09"))
        check("review next week", "review", T.day("2026-12-14"))
    }

    func test_weekdays() {
        check("dentist fri", "dentist", T.day("2026-12-11"))
        check("email by friday", "email", T.day("2026-12-11"))
        check("standup tue", "standup", T.day("2026-12-15"))
        check("next monday sync", "sync", T.day("2026-12-14"))
        check("meet thurs 4pm", "meet", T.at("2026-12-10 16:00"))
        check("dentist on friday 3:30pm", "dentist", T.at("2026-12-11 15:30"))
        check("dentist fri", "dentist", T.day("2026-12-18"), now: T.date("2026-12-11 19:00"))
    }

    func test_calendarDates() {
        check("party dec 12 3pm", "party", T.at("2026-12-12 15:00"))
        check("trip 12th dec", "trip", T.day("2026-12-12"))
        check("taxes jan 15", "taxes", T.day("2027-01-15"))
        check("renew dec 1", "renew", T.day("2027-12-01"))
        check("call 12/25", "call", T.day("2026-12-25"))
        check("feb 30 thing", "feb 30 thing", nil)
    }

    func test_times() {
        check("call bank 2pm", "call bank", T.at("2026-12-08 14:00"))
        check("call bank 9am", "call bank", T.at("2026-12-09 09:00"))
        check("gym tomorrow 6am", "gym", T.at("2026-12-09 06:00"))
        check("call mom at 5", "call mom", T.at("2026-12-08 17:00"))
        check("meet at 11", "meet", T.at("2026-12-08 11:00"))
        check("meeting at 10", "meeting", T.at("2026-12-09 10:00"))
        check("lunch at noon", "lunch", T.at("2026-12-08 12:00"))
        check("lunch 12pm", "lunch", T.at("2026-12-08 12:00"))
        check("call 12am", "call", T.at("2026-12-09 00:00"))
        check("standup 09:30", "standup", T.at("2026-12-09 09:30"))
        check("train 17:45", "train", T.at("2026-12-08 17:45"))
        check("@5pm call", "call", T.at("2026-12-08 17:00"))
        check("pay 25:00", "pay 25:00", nil)
    }

    func test_specialPhrases() {
        check("laundry tonight", "laundry", T.at("2026-12-08 20:00"))
        check("laundry tonight 9pm", "laundry", T.at("2026-12-08 21:00"))
        check("report eod", "report", T.at("2026-12-08 18:00"))
        check("hike this weekend", "hike", T.at("2026-12-12 10:00"))
        check("hike this weekend", "hike", T.at("2026-12-12 10:00"), now: T.date("2026-12-12 09:00"))
        check("hike this weekend", "hike", T.at("2026-12-19 10:00"), now: T.date("2026-12-12 11:00"))
    }

    func test_relativeOffsets() {
        check("stretch in 30 min", "stretch", T.at("2026-12-08 10:30"))
        check("check oven in 2 hours", "check oven", T.at("2026-12-08 12:00"))
        check("follow up in 3 days", "follow up", T.day("2026-12-11"))
        check("follow up in 3 days 5pm", "follow up", T.at("2026-12-11 17:00"))
    }

    func test_quotesProtectText() {
        check("watch \"friday night lights\"", "watch friday night lights", nil)
        check("\"tomorrow\" by the weeknd sat", "tomorrow by the weeknd", T.day("2026-12-12"))
        check("\"monday\" meeting notes", "monday meeting notes", nil)
    }

    func test_titleCleanupAndCase() {
        check("GYM TOMORROW 6AM", "GYM", T.at("2026-12-09 06:00"))
        check("call mom, tomorrow", "call mom", T.day("2026-12-09"))
        check("tomorrow", "", T.day("2026-12-09"))
    }

    func test_nextWeekFromSunday() {
        check("plan next week", "plan", T.day("2026-12-14"), now: T.date("2026-12-13 09:00"))
    }
}
