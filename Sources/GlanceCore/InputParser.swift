import Foundation

/// What the add or edit field says: a title plus an optional date, list and priority.
public struct ParsedTask: Equatable, Sendable {
    public var title: String
    public var due: DueDate?
    /// The list a `#list` token picked.
    public var listID: String?
    /// A `#word` that matched no writable list. It stays in the title.
    public var unknownList: String?
    /// 0 none, 1 high (`!!!`), 5 medium (`!!`), 9 low (`!`).
    public var priority: Int

    public init(title: String, due: DueDate? = nil, listID: String? = nil, unknownList: String? = nil, priority: Int = 0) {
        self.title = title
        self.due = due
        self.listID = listID
        self.unknownList = unknownList
        self.priority = priority
    }
}

/// `DateParser` plus the quick-add tokens: `#list` (prefix match, spaces and case ignored) and a standalone
/// `!`, `!!` or `!!!`. Text in double quotes is never a token.
public struct InputParser {
    public let dates: DateParser

    public init(calendar: Calendar = .autoupdatingCurrent) {
        dates = DateParser(calendar: calendar)
    }

    /// `verbatim` (⌥Return) skips date detection but still honours `#list` and `!`.
    public func parse(_ text: String, now: Date, lists: [ReminderList], verbatim: Bool = false) -> ParsedTask {
        var result = ParsedTask(title: "")
        var words: [String] = []
        var inQuote = false
        for word in text.split(separator: " ", omittingEmptySubsequences: true).map(String.init) {
            let quoteCount = word.filter { "\"“”".contains($0) }.count
            defer { if quoteCount % 2 == 1 { inQuote.toggle() } }
            guard !inQuote, quoteCount == 0 else { words.append(word); continue }
            if result.priority == 0, let p = Self.priority(word) {
                result.priority = p
                continue
            }
            if result.listID == nil, word.count > 1, word.hasPrefix("#") {
                let name = String(word.dropFirst())
                if let list = Self.matchList(name, in: lists) {
                    result.listID = list.id
                    continue
                }
                if result.unknownList == nil { result.unknownList = name }
            }
            words.append(word)
        }
        let rest = words.joined(separator: " ")
        if verbatim {
            result.title = rest
        } else {
            let parsed = dates.parse(rest, now: now)
            result.title = parsed.title
            result.due = parsed.due
        }
        return result
    }

    /// The partial list name after a trailing `#` ("essay #co" → "co"), for autocomplete.
    public static func listQuery(in text: String) -> String? {
        guard let hash = text.lastIndex(of: "#") else { return nil }
        if hash != text.startIndex, !text[text.index(before: hash)].isWhitespace { return nil }
        let query = text[text.index(after: hash)...]
        guard query.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" }) else { return nil }
        return String(query)
    }

    /// Writable lists whose name starts with `query`; an exact name comes first.
    public static func lists(matching query: String, in lists: [ReminderList]) -> [ReminderList] {
        let q = slug(query)
        let matches = lists.filter { $0.isWritable && slug($0.title).hasPrefix(q) }
        return matches.filter { slug($0.title) == q } + matches.filter { slug($0.title) != q }
    }

    static func matchList(_ name: String, in lists: [ReminderList]) -> ReminderList? {
        guard !slug(name).isEmpty else { return nil }
        return Self.lists(matching: name, in: lists).first
    }

    /// "Long Term" → "longterm": the form typed after `#`.
    public static func slug(_ s: String) -> String {
        String(s.lowercased().filter { $0.isLetter || $0.isNumber })
    }

    static func priority(_ word: String) -> Int? {
        switch word {
        case "!": return Priority.low
        case "!!": return Priority.medium
        case "!!!": return Priority.high
        default: return nil
        }
    }
}
