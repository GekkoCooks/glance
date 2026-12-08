import Foundation

/// A reminder's due date. Date-only dues are stored at the start of their day.
public struct DueDate: Equatable, Hashable, Sendable {
    public var date: Date
    public var hasTime: Bool

    public init(date: Date, hasTime: Bool) {
        self.date = date
        self.hasTime = hasTime
    }

    /// A date-only due on the day containing `date`.
    public static func day(_ date: Date, calendar: Calendar) -> DueDate {
        DueDate(date: calendar.startOfDay(for: date), hasTime: false)
    }
}

public struct ReminderList: Equatable, Hashable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var colorHex: String
    public var isWritable: Bool

    public init(id: String, title: String, colorHex: String = "#8E8E93", isWritable: Bool = true) {
        self.id = id
        self.title = title
        self.colorHex = colorHex
        self.isWritable = isWritable
    }
}

public struct ReminderItem: Equatable, Hashable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var listID: String
    public var due: DueDate?
    public var isCompleted: Bool
    public var creationDate: Date?
    /// Reminders priority: 0 none, 1 high, 5 medium, 9 low.
    public var priority: Int
    public var notes: String?
    public var url: URL?
    public var isRecurring: Bool
    public var completionDate: Date?

    public init(id: String, title: String, listID: String, due: DueDate? = nil,
                isCompleted: Bool = false, creationDate: Date? = nil, priority: Int = 0,
                notes: String? = nil, url: URL? = nil, isRecurring: Bool = false, completionDate: Date? = nil) {
        self.id = id
        self.title = title
        self.listID = listID
        self.due = due
        self.isCompleted = isCompleted
        self.creationDate = creationDate
        self.priority = priority
        self.notes = notes
        self.url = url
        self.isRecurring = isRecurring
        self.completionDate = completionDate
    }

    /// True when there is something to show in the notes peek.
    public var hasNotes: Bool {
        !(notes?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true) || url != nil
    }
}

public enum Priority {
    public static let high = 1, medium = 5, low = 9

    /// "!!!", "!!", "!" or nil, as typed in the add field.
    public static func mark(_ priority: Int) -> String? {
        switch priority {
        case 1...4: return "!!!"
        case 5: return "!!"
        case 6...9: return "!"
        default: return nil
        }
    }

    public static func name(_ priority: Int) -> String? {
        switch priority {
        case 1...4: return "High"
        case 5: return "Medium"
        case 6...9: return "Low"
        default: return nil
        }
    }
}
