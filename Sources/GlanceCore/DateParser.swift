import Foundation

public struct ParsedInput: Equatable, Sendable {
    public var title: String
    public var due: DueDate?

    public init(title: String, due: DueDate?) {
        self.title = title
        self.due = due
    }
}

/// Turns "gym tomorrow 6am" into title "gym" + a due date. Deterministic: everything is
/// relative to the `now` passed in. Text inside double quotes is never treated as a date.
public struct DateParser {
    public var calendar: Calendar

    public init(calendar: Calendar = .autoupdatingCurrent) {
        self.calendar = calendar
    }

    public func parse(_ text: String, now: Date) -> ParsedInput {
        let original = text as NSString
        let masked = NSMutableString(string: text)
        let quoted = Rx.quoted.matches(in: text, range: NSRange(location: 0, length: original.length)).map(\.range)
        for r in quoted { Self.mask(masked, r) }

        var consumed: [NSRange] = []
        func take(_ r: NSRange) {
            consumed.append(r)
            Self.mask(masked, r)
        }

        let today = calendar.startOfDay(for: now)
        var day: Date?
        var time: (hour: Int, minute: Int)?
        var absolute: Date?

        // 1. "in N minutes/hours/days"
        if let m = Self.first(Rx.relative, in: masked), let n = Int(masked.substring(with: m.range(at: 1))) {
            let unit = masked.substring(with: m.range(at: 2)).lowercased()
            if unit.hasPrefix("d") {
                day = calendar.date(byAdding: .day, value: n, to: today)
            } else if unit.hasPrefix("h") {
                absolute = now.addingTimeInterval(TimeInterval(n * 3600))
            } else {
                absolute = now.addingTimeInterval(TimeInterval(n * 60))
            }
            take(m.range)
        }

        // 2. tonight / eod / this weekend (day + default time)
        if absolute == nil, day == nil, let m = Self.first(Rx.special, in: masked) {
            let word = masked.substring(with: m.range(at: 1)).lowercased()
            switch word {
            case "tonight": day = today; time = (20, 0)
            case "eod": day = today; time = (18, 0)
            default: day = upcomingSaturday(now: now); time = (10, 0)
            }
            take(m.range)
        }

        // 3. explicit day
        if absolute == nil, day == nil, let match = matchDay(in: masked as String, now: now) {
            day = match.0
            take(match.1)
        }

        // 4. explicit time (overrides a special phrase's default time)
        if absolute == nil, let match = matchTime(in: masked as String) {
            time = match.0
            take(match.1)
        }

        let due: DueDate?
        if let absolute {
            due = DueDate(date: absolute, hasTime: true)
        } else if let time {
            var d = calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: day ?? today)!
            if day == nil, d <= now { d = calendar.date(byAdding: .day, value: 1, to: d)! }
            due = DueDate(date: d, hasTime: true)
        } else if let day {
            due = DueDate(date: day, hasTime: false)
        } else {
            due = nil
        }
        return ParsedInput(title: Self.title(from: original, removing: consumed, quoted: quoted), due: due)
    }

    // MARK: - Day matching

    private func matchDay(in s: String, now: Date) -> (Date, NSRange)? {
        let ns = s as NSString
        let today = calendar.startOfDay(for: now)
        if let m = Self.first(Rx.today, in: ns) { return (today, m.range) }
        if let m = Self.first(Rx.tomorrow, in: ns) {
            return (calendar.date(byAdding: .day, value: 1, to: today)!, m.range)
        }
        if let m = Self.first(Rx.nextWeek, in: ns) { return (nextWeekday(2, after: now), m.range) }
        if let m = Self.first(Rx.weekday, in: ns) {
            let key = String(ns.substring(with: m.range(at: 1)).lowercased().prefix(3))
            if let wd = Self.weekdays[key] { return (nextWeekday(wd, after: now), m.range) }
        }
        if let m = Self.first(Rx.monthDay, in: ns),
           let month = Self.month(ns.substring(with: m.range(at: 1))),
           let d = Int(ns.substring(with: m.range(at: 2))),
           let date = upcomingDate(month: month, day: d, now: now) {
            return (date, m.range)
        }
        if let m = Self.first(Rx.dayMonth, in: ns),
           let d = Int(ns.substring(with: m.range(at: 1))),
           let month = Self.month(ns.substring(with: m.range(at: 2))),
           let date = upcomingDate(month: month, day: d, now: now) {
            return (date, m.range)
        }
        if let m = Self.first(Rx.slash, in: ns),
           let month = Int(ns.substring(with: m.range(at: 1))),
           let d = Int(ns.substring(with: m.range(at: 2))),
           let date = upcomingDate(month: month, day: d, now: now) {
            return (date, m.range)
        }
        return nil
    }

    /// Next occurrence of `weekday` (1 = Sunday … 7 = Saturday) strictly after today.
    private func nextWeekday(_ weekday: Int, after now: Date) -> Date {
        let current = calendar.component(.weekday, from: now)
        var delta = (weekday - current + 7) % 7
        if delta == 0 { delta = 7 }
        return calendar.date(byAdding: .day, value: delta, to: calendar.startOfDay(for: now))!
    }

    private func upcomingSaturday(now: Date) -> Date {
        let today = calendar.startOfDay(for: now)
        let current = calendar.component(.weekday, from: now)
        var delta = (7 - current + 7) % 7
        if delta == 0, now >= calendar.date(bySettingHour: 10, minute: 0, second: 0, of: today)! { delta = 7 }
        return calendar.date(byAdding: .day, value: delta, to: today)!
    }

    /// This year's month/day, or next year's if already past. Nil for impossible dates.
    private func upcomingDate(month: Int, day: Int, now: Date) -> Date? {
        let today = calendar.startOfDay(for: now)
        let year = calendar.component(.year, from: now)
        for y in [year, year + 1] {
            guard let d = calendar.date(from: DateComponents(year: y, month: month, day: day)) else { return nil }
            let check = calendar.dateComponents([.month, .day], from: d)
            guard check.month == month, check.day == day else { return nil }
            if d >= today { return d }
        }
        return nil
    }

    // MARK: - Time matching

    private func matchTime(in s: String) -> ((hour: Int, minute: Int), NSRange)? {
        let ns = s as NSString
        if let m = Self.first(Rx.ampm, in: ns), let h = Int(ns.substring(with: m.range(at: 1))) {
            let minute = Self.group(m, 2, in: ns).flatMap { Int($0) } ?? 0
            let pm = ns.substring(with: m.range(at: 3)).lowercased() == "pm"
            if (1...12).contains(h), (0...59).contains(minute) {
                return (((h % 12) + (pm ? 12 : 0), minute), m.range)
            }
        }
        if let m = Self.first(Rx.clock, in: ns) {
            let hs = ns.substring(with: m.range(at: 1))
            if let h = Int(hs), let minute = Int(ns.substring(with: m.range(at: 2))),
               (0...23).contains(h), (0...59).contains(minute) {
                return ((Self.bareHour(hs, h), minute), m.range)
            }
        }
        if let m = Self.first(Rx.atHour, in: ns) {
            let hs = ns.substring(with: m.range(at: 1))
            if let h = Int(hs), (0...23).contains(h) {
                return ((Self.bareHour(hs, h), 0), m.range)
            }
        }
        if let m = Self.first(Rx.noon, in: ns) { return ((12, 0), m.range) }
        return nil
    }

    /// A single-digit hour 1–7 with no am/pm means afternoon ("at 5" → 17:00).
    private static func bareHour(_ text: String, _ hour: Int) -> Int {
        (text.count == 1 && (1...7).contains(hour)) ? hour + 12 : hour
    }

    // MARK: - Helpers

    private static func title(from s: NSString, removing consumed: [NSRange], quoted: [NSRange]) -> String {
        var cuts = consumed
        for q in quoted {
            cuts.append(NSRange(location: q.location, length: 1))
            cuts.append(NSRange(location: NSMaxRange(q) - 1, length: 1))
        }
        let out = NSMutableString(string: s)
        for r in cuts.sorted(by: { $0.location > $1.location }) {
            out.replaceCharacters(in: r, with: " ")
        }
        var t = (out as String)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        while let last = t.last, ",;-".contains(last) {
            t.removeLast()
            t = t.trimmingCharacters(in: .whitespaces)
        }
        return t
    }

    private static func mask(_ s: NSMutableString, _ r: NSRange) {
        s.replaceCharacters(in: r, with: String(repeating: "\u{1}", count: r.length))
    }

    private static func first(_ re: NSRegularExpression, in s: NSString) -> NSTextCheckingResult? {
        re.firstMatch(in: s as String, range: NSRange(location: 0, length: s.length))
    }

    private static func group(_ m: NSTextCheckingResult, _ i: Int, in s: NSString) -> String? {
        let r = m.range(at: i)
        return r.location == NSNotFound ? nil : s.substring(with: r)
    }

    private static func month(_ name: String) -> Int? {
        months[String(name.lowercased().prefix(3))]
    }

    private static let weekdays = ["sun": 1, "mon": 2, "tue": 3, "wed": 4, "thu": 5, "fri": 6, "sat": 7]
    private static let months = ["jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5, "jun": 6,
                                 "jul": 7, "aug": 8, "sep": 9, "oct": 10, "nov": 11, "dec": 12]
}

private enum Rx {
    static func make(_ pattern: String) -> NSRegularExpression {
        try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }
    static let dayPrefix = #"(?:(?:on|by|due)\s+)?"#
    static let timePrefix = #"(?:\b(?:at|by)\s+|@\s*|\b)"#
    static let monthName = #"(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)"#

    static let quoted = make(#"["“][^"”]*["”]"#)
    static let relative = make(#"\bin\s+(\d{1,3})\s*(minutes|minute|mins|min|m|hours|hour|hrs|hr|h|days|day|d)\b"#)
    static let special = make(#"\b(tonight|eod|this\s+weekend)\b(?!['’])"#)
    static let today = make(#"\b"# + dayPrefix + #"today\b(?!['’])"#)
    static let tomorrow = make(#"\b"# + dayPrefix + #"(?:tomorrow|tmrw|tmr)\b(?!['’])"#)
    static let nextWeek = make(#"\bnext\s+week\b"#)
    static let weekday = make(#"\b"# + dayPrefix + #"(?:next\s+)?(mon(?:day)?|tue(?:s(?:day)?)?|wed(?:nesday)?|thu(?:r(?:s(?:day)?)?)?|fri(?:day)?|sat(?:urday)?|sun(?:day)?)\b(?!['’])"#)
    static let monthDay = make(#"\b"# + dayPrefix + monthName + #"\.?\s+(\d{1,2})(?:st|nd|rd|th)?\b"#)
    static let dayMonth = make(#"\b"# + dayPrefix + #"(\d{1,2})(?:st|nd|rd|th)?\s+(?:of\s+)?"# + monthName + #"\b"#)
    static let slash = make(#"\b"# + dayPrefix + #"(\d{1,2})/(\d{1,2})\b"#)
    static let ampm = make(timePrefix + #"(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b"#)
    static let clock = make(timePrefix + #"(\d{1,2}):(\d{2})\b"#)
    static let atHour = make(#"(?:\b(?:at|by)\s+|@\s*)(\d{1,2})\b(?!:)"#)
    static let noon = make(timePrefix + #"noon\b"#)
}
