import Foundation

/// Short, human labels for due dates: "2:00 PM", "Tomorrow, 6:00 AM", "Fri", "Dec 25".
public struct DueFormatter {
    public var calendar: Calendar
    public var locale: Locale

    public init(calendar: Calendar = .autoupdatingCurrent, locale: Locale = .autoupdatingCurrent) {
        self.calendar = calendar
        self.locale = locale
    }

    /// For timed dues today, returns just the time unless `alwaysShowDay`.
    public func label(_ due: DueDate, now: Date, alwaysShowDay: Bool = false) -> String {
        let day = dayLabel(for: due.date, now: now)
        guard due.hasTime else { return day }
        let time = format(due.date, template: "jmm")
        if day == "Today" && !alwaysShowDay { return time }
        return "\(day), \(time)"
    }

    private func dayLabel(for date: Date, now: Date) -> String {
        let from = calendar.startOfDay(for: now)
        let to = calendar.startOfDay(for: date)
        let diff = calendar.dateComponents([.day], from: from, to: to).day ?? 0
        switch diff {
        case 0: return "Today"
        case 1: return "Tomorrow"
        case -1: return "Yesterday"
        case 2...6, -6 ... -2: return format(date, template: "EEE")
        default:
            let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: now)
            return format(date, template: sameYear ? "MMMd" : "yMMMd")
        }
    }

    /// "2:00 PM".
    public func time(_ date: Date) -> String {
        format(date, template: "jmm")
    }

    /// "Tomorrow" or "Thursday" for section headers.
    public func dayHeading(_ date: Date, now: Date) -> String {
        let diff = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
        switch diff {
        case 0: return "Today"
        case 1: return "Tomorrow"
        default: return format(date, template: "EEEE")
        }
    }

    public func format(_ date: Date, template: String) -> String {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.locale = locale
        f.setLocalizedDateFormatFromTemplate(template)
        // Newer ICU uses a narrow no-break space before AM/PM; normalise to a plain space.
        return f.string(from: date).replacingOccurrences(of: "\u{202F}", with: " ")
    }
}
