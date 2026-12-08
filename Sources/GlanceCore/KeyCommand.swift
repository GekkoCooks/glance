import Foundation

/// Panel keyboard commands, decoupled from NSEvent so the mapping is testable.
public enum KeyCommand: Equatable, Sendable {
    case escape, up, down, space, returnKey, optionReturn, commandDelete, undo, redo
    case commandDigit(Int)
    /// D: open the reschedule strip. Digits pick a reschedule option.
    case reschedule, digit(Int)
    case left, right, tab
    /// ⌘M: tuck into the gecko.
    case minimize

    /// `characters` is NSEvent.charactersIgnoringModifiers.
    public static func from(keyCode: UInt16, characters: String?, command: Bool, option: Bool,
                            shift: Bool, control: Bool) -> KeyCommand? {
        if control { return nil }
        switch keyCode {
        case 53: return (command || option) ? nil : .escape
        case 36, 76:
            if command { return nil }
            return option ? .optionReturn : .returnKey
        case 49: return (command || option || shift) ? nil : .space
        case 126: return (command || option || shift) ? nil : .up
        case 125: return (command || option || shift) ? nil : .down
        case 123: return (command || option || shift) ? nil : .left
        case 124: return (command || option || shift) ? nil : .right
        case 48: return (command || option || shift) ? nil : .tab
        case 51: return command ? .commandDelete : nil
        default: break
        }
        if !command, !option, !shift, let c = characters {
            if c == "d" { return .reschedule }
            if let d = Int(c), (1...9).contains(d) { return .digit(d) }
            return nil
        }
        guard command, !option, let c = characters?.lowercased() else { return nil }
        if c == "m", !shift { return .minimize }
        if c == "z" { return shift ? .redo : .undo }
        if !shift, let d = Int(c), (1...9).contains(d) { return .commandDigit(d) }
        return nil
    }
}
