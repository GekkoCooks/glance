import Foundation
@testable import GlanceCore

/// Fixed time and calendar so tests are deterministic.
enum T {
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        c.locale = Locale(identifier: "en_US")
        return c
    }()

    static func date(_ s: String) -> Date {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        guard let d = f.date(from: s) else { fatalError("bad test date \(s)") }
        return d
    }

    /// Tuesday, 8 December 2026, 10:00 UTC.
    static let now = date("2026-12-08 10:00")

    static func day(_ s: String) -> DueDate { DueDate(date: date(s + " 00:00"), hasTime: false) }
    static func at(_ s: String) -> DueDate { DueDate(date: date(s), hasTime: true) }

    static func item(_ id: String, _ title: String, list: String = "inbox", due: DueDate? = nil,
                     created: String? = "2026-12-01 09:00") -> ReminderItem {
        ReminderItem(id: id, title: title, listID: list, due: due, isCompleted: false,
                     creationDate: created.map { date($0) })
    }
}
