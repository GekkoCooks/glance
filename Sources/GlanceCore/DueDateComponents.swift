import Foundation

/// Converts between `DueDate` and the `DateComponents` EventKit stores on a reminder.
public enum DueDateComponents {
    public static func components(from due: DueDate, calendar: Calendar = .autoupdatingCurrent) -> DateComponents {
        if due.hasTime {
            var c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: due.date)
            c.timeZone = calendar.timeZone
            return c
        }
        return calendar.dateComponents([.year, .month, .day], from: due.date)
    }

    public static func due(from components: DateComponents?, calendar: Calendar = .autoupdatingCurrent) -> DueDate? {
        guard let components, components.year != nil, components.month != nil, components.day != nil else {
            return nil
        }
        var cal = calendar
        if let tz = components.timeZone { cal.timeZone = tz }
        var c = components
        c.calendar = nil
        guard let date = cal.date(from: c) else { return nil }
        if components.hour != nil { return DueDate(date: date, hasTime: true) }
        return DueDate(date: calendar.startOfDay(for: date), hasTime: false)
    }
}
