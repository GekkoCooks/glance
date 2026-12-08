import Foundation

/// One choice in the reschedule strip. A nil `preset` means "Pick a date…".
public struct RescheduleOption: Equatable, Sendable {
    public var title: String
    public var detail: String
    public var preset: DuePreset?
}

extension PanelViewModel {
    // MARK: - Reschedule strip

    public func rescheduleOptions(for id: String) -> [RescheduleOption] {
        let now = clock()
        let current = item(id)?.due
        func due(_ p: DuePreset) -> DueDate { self.due(for: p, current: current, now: now)! }
        func dayAndTime(_ d: DueDate) -> String {
            let day = formatter.format(d.date, template: "EEE")
            return d.hasTime ? "\(day), \(formatter.time(d.date))" : day
        }
        let evening = due(.thisEvening)
        return [
            RescheduleOption(title: "In an hour", detail: formatter.time(due(.inAnHour).date), preset: .inAnHour),
            RescheduleOption(title: "This evening",
                             detail: calendar.isDate(evening.date, inSameDayAs: now)
                                 ? formatter.time(evening.date) : formatter.label(evening, now: now, alwaysShowDay: true),
                             preset: .thisEvening),
            RescheduleOption(title: "Tomorrow", detail: dayAndTime(due(.tomorrow)), preset: .tomorrow),
            RescheduleOption(title: "This weekend", detail: dayAndTime(due(.thisWeekend)), preset: .thisWeekend),
            RescheduleOption(title: "Next week", detail: formatter.format(due(.nextWeek).date, template: "EEEMMMd"),
                             preset: .nextWeek),
            RescheduleOption(title: "Pick a date…", detail: "Calendar", preset: nil),
        ]
    }

    public func openReschedule(id: String) {
        guard let current = item(id), !current.isCompleted else { return }
        if editingID != nil { commitEdit() }
        peekID = nil
        selectedID = id
        rescheduleIndex = 0
        rescheduleID = id
        if focus != .list {
            focus = .list
            focusRequest += 1
        }
    }

    public func closeReschedule() {
        rescheduleID = nil
    }

    /// Applies option `index` (0-based) of the open strip.
    public func chooseReschedule(_ index: Int) {
        guard let id = rescheduleID else { return }
        let options = rescheduleOptions(for: id)
        guard options.indices.contains(index) else { return }
        rescheduleID = nil
        if let preset = options[index].preset {
            applyPreset(preset, id: id)
        } else {
            datePickerID = id
        }
    }

    /// The due date a preset gives. Tomorrow and Next week keep an existing time of day.
    func due(for preset: DuePreset, current: DueDate?, now: Date) -> DueDate? {
        let today = calendar.startOfDay(for: now)
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: today)! }
        func at(_ d: Date, _ hour: Int, _ minute: Int = 0) -> DueDate {
            DueDate(date: calendar.date(bySettingHour: hour, minute: minute, second: 0, of: d)!, hasTime: true)
        }
        func keepTime(_ d: Date) -> DueDate {
            guard let current, current.hasTime else { return .day(d, calendar: calendar) }
            let c = calendar.dateComponents([.hour, .minute], from: current.date)
            return at(d, c.hour ?? 9, c.minute ?? 0)
        }
        let weekday = calendar.component(.weekday, from: today)   // 1 = Sunday … 7 = Saturday
        switch preset {
        case .none:
            return nil
        case .today:
            return .day(now, calendar: calendar)
        case .tomorrow:
            return keepTime(day(1))
        case .nextWeek:
            let diff = (2 - weekday + 7) % 7
            return keepTime(day(diff == 0 ? 7 : diff))
        case .inAnHour:
            // An hour from now, rounded up to the next half hour.
            let target = now.addingTimeInterval(3600)
            let hour = calendar.dateInterval(of: .hour, for: target)!.start
            let past = target.timeIntervalSince(hour)
            let rounded = past == 0 ? target : hour.addingTimeInterval(past <= 1800 ? 1800 : 3600)
            return DueDate(date: rounded, hasTime: true)
        case .thisEvening:
            let six = at(today, 18)
            return six.date > now ? six : at(day(1), 18)
        case .thisWeekend:
            var diff = (7 - weekday + 7) % 7
            if diff == 0, now >= at(today, 10).date { diff = 7 }
            return at(day(diff), 10)
        }
    }

    // MARK: - Notes peek

    public func togglePeek(id: String) {
        guard item(id)?.hasNotes == true else { return }
        peekID = peekID == id ? nil : id
    }
}
