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

    public init(id: String, title: String, listID: String, due: DueDate? = nil,
                isCompleted: Bool = false, creationDate: Date? = nil) {
        self.id = id
        self.title = title
        self.listID = listID
        self.due = due
        self.isCompleted = isCompleted
        self.creationDate = creationDate
    }
}
