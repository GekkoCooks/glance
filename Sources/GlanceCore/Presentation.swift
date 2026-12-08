import Foundation

/// Where Glance is: full panel, tucked into the gecko, or fully hidden.
public enum PanelMode: String, Sendable {
    case expanded, tucked, hidden
}

public enum PresentationEvent: Sendable {
    case hotkey, escape, tuckButton, geckoClicked, menuBarClicked, hideGecko, showGecko
}

public enum Presentation {
    /// The next mode. `panelIsKey` only matters for the hotkey: an open panel that isn't focused
    /// gets focus instead of tucking away.
    public static func next(_ mode: PanelMode, _ event: PresentationEvent, panelIsKey: Bool) -> PanelMode {
        switch (mode, event) {
        case (_, .hideGecko):
            return .hidden
        case (.hidden, .showGecko):
            return .tucked
        case (.expanded, .hotkey):
            return panelIsKey ? .tucked : .expanded
        case (.expanded, .escape), (.expanded, .tuckButton), (.expanded, .menuBarClicked):
            return .tucked
        case (.tucked, .hotkey), (.tucked, .geckoClicked), (.tucked, .menuBarClicked),
             (.hidden, .hotkey), (.hidden, .menuBarClicked):
            return .expanded
        default:
            return mode
        }
    }
}
