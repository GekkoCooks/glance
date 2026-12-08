import Foundation

/// Pure filtering and ordering rules for the panel's tabs.
public enum TaskQuery {
    public static func isOverdue(_ item: ReminderItem, now: Date, calendar: Calendar) -> Bool {
        guard let due = item.due else { return false }
        if due.hasTime { return due.date < now }
        return due.date < calendar.startOfDay(for: now)
    }

    /// Everything due before tomorrow: overdue first (oldest first), then timed today by time,
    /// then date-only today by creation date.
    public static func today(_ items: [ReminderItem], now: Date, calendar: Calendar) -> [ReminderItem] {
        let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))!
        let members = items.filter { item in
            guard let due = item.due else { return false }
            return due.date < startOfTomorrow
        }
        func group(_ item: ReminderItem) -> Int {
            if isOverdue(item, now: now, calendar: calendar) { return 0 }
            return item.due!.hasTime ? 1 : 2
        }
        return members.sorted { a, b in
            let ga = group(a), gb = group(b)
            if ga != gb { return ga < gb }
            return ga == 2 ? byCreation(a, b) : byDue(a, b)
        }
    }

    /// Reminders due in the 7 days after today, soonest first.
    public static func upcoming(_ items: [ReminderItem], now: Date, calendar: Calendar, days: Int = 7) -> [ReminderItem] {
        let start = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))!
        let end = calendar.date(byAdding: .day, value: days, to: start)!
        return items.filter { item in
            guard let due = item.due else { return false }
            return due.date >= start && due.date < end
        }.sorted(by: byDue)
    }

    /// One list's reminders: dated first (soonest first), then undated by creation date.
    public static func list(_ listID: String, _ items: [ReminderItem]) -> [ReminderItem] {
        items.filter { $0.listID == listID }.sorted { a, b in
            switch (a.due, b.due) {
            case (.some, .some): return byDue(a, b)
            case (.some, .none): return true
            case (.none, .some): return false
            case (.none, .none): return byCreation(a, b)
            }
        }
    }

    static func byDue(_ a: ReminderItem, _ b: ReminderItem) -> Bool {
        let da = a.due!, db = b.due!
        if da.date != db.date { return da.date < db.date }
        if da.hasTime != db.hasTime { return !da.hasTime }
        return byCreation(a, b)
    }

    static func byCreation(_ a: ReminderItem, _ b: ReminderItem) -> Bool {
        switch (a.creationDate, b.creationDate) {
        case let (ca?, cb?) where ca != cb: return ca < cb
        case (.some, .none): return true
        case (.none, .some): return false
        default:
            if a.title != b.title { return a.title.localizedStandardCompare(b.title) == .orderedAscending }
            return a.id < b.id
        }
    }
}
