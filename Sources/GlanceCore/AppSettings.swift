import Combine
import CoreGraphics
import Foundation

public struct Hotkey: Codable, Equatable, Sendable {
    public var keyCode: UInt32
    public var carbonModifiers: UInt32
    public var display: String

    public init(keyCode: UInt32, carbonModifiers: UInt32, display: String) {
        self.keyCode = keyCode
        self.carbonModifiers = carbonModifiers
        self.display = display
    }

    /// ⌥ Space. 49 = kVK_Space, 0x0800 = Carbon optionKey.
    public static let `default` = Hotkey(keyCode: 49, carbonModifiers: 0x0800, display: "⌥Space")
}

@MainActor
public final class AppSettings: ObservableObject {
    private enum Key {
        static let tabs = "tabListIDs"
        static let hotkey = "hotkey"
        static let loginItem = "didSetUpLoginItem"
        static let geckoAnchor = "geckoAnchor"
        static let showUpcoming = "showUpcoming"
    }

    private let defaults: UserDefaults

    /// Reminders list identifiers shown as tabs after Today, in order.
    @Published public var tabListIDs: [String] {
        didSet { defaults.set(tabListIDs, forKey: Key.tabs) }
    }
    @Published public var hotkey: Hotkey {
        didSet { defaults.set(try? JSONEncoder().encode(hotkey), forKey: Key.hotkey) }
    }
    /// True once the app has registered itself as a login item on first launch.
    @Published public var didSetUpLoginItem: Bool {
        didSet { defaults.set(didSetUpLoginItem, forKey: Key.loginItem) }
    }
    /// Top-right corner shared by the panel and the gecko. Nil until the user moves either.
    @Published public var geckoAnchor: CGPoint? {
        didSet {
            if let p = geckoAnchor { defaults.set([Double(p.x), Double(p.y)], forKey: Key.geckoAnchor) }
            else { defaults.removeObject(forKey: Key.geckoAnchor) }
        }
    }
    /// Whether the Upcoming tab (next 7 days) appears after Today.
    @Published public var showUpcoming: Bool {
        didSet { defaults.set(showUpcoming, forKey: Key.showUpcoming) }
    }
    /// Not persisted: set when the hotkey could not be registered.
    @Published public var hotkeyConflict = false
    /// Not persisted: true while Settings is recording a new shortcut.
    @Published public var isRecordingHotkey = false

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        tabListIDs = defaults.stringArray(forKey: Key.tabs) ?? []
        hotkey = defaults.data(forKey: Key.hotkey).flatMap { try? JSONDecoder().decode(Hotkey.self, from: $0) } ?? .default
        didSetUpLoginItem = defaults.bool(forKey: Key.loginItem)
        showUpcoming = defaults.object(forKey: Key.showUpcoming) as? Bool ?? true
        if let xy = defaults.array(forKey: Key.geckoAnchor) as? [Double], xy.count == 2 {
            geckoAnchor = CGPoint(x: xy[0], y: xy[1])
        } else {
            geckoAnchor = nil
        }
    }

    public func setTab(_ listID: String, enabled: Bool) {
        if enabled {
            if !tabListIDs.contains(listID) { tabListIDs.append(listID) }
        } else {
            tabListIDs.removeAll { $0 == listID }
        }
    }

    /// Same semantics as SwiftUI's `onMove` (destination is an offset in the original array).
    public func moveTabs(fromOffsets source: IndexSet, toOffset destination: Int) {
        let moving = source.map { tabListIDs[$0] }
        var rest = tabListIDs.enumerated().filter { !source.contains($0.offset) }.map(\.element)
        let insertAt = destination - source.filter { $0 < destination }.count
        rest.insert(contentsOf: moving, at: max(0, min(insertAt, rest.count)))
        tabListIDs = rest
    }
}
