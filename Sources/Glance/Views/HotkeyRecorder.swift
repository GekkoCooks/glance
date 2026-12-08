import AppKit
import Carbon.HIToolbox
import GlanceCore
import SwiftUI

extension Hotkey {
    /// Builds a hotkey from a key press. Requires ⌘, ⌥ or ⌃ so plain typing can't become global.
    init?(event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard flags.contains(.command) || flags.contains(.option) || flags.contains(.control) else { return nil }
        var mods: UInt32 = 0
        var symbols = ""
        if flags.contains(.control) { mods |= UInt32(controlKey); symbols += "⌃" }
        if flags.contains(.option) { mods |= UInt32(optionKey); symbols += "⌥" }
        if flags.contains(.shift) { mods |= UInt32(shiftKey); symbols += "⇧" }
        if flags.contains(.command) { mods |= UInt32(cmdKey); symbols += "⌘" }
        let name: String
        switch Int(event.keyCode) {
        case kVK_Space: name = "Space"
        case kVK_Return: name = "Return"
        case kVK_Tab: name = "Tab"
        default: name = (event.charactersIgnoringModifiers ?? "?").uppercased()
        }
        self.init(keyCode: UInt32(event.keyCode), carbonModifiers: mods, display: symbols + name)
    }
}

struct HotkeyRecorder: View {
    @ObservedObject var settings: AppSettings
    @State private var monitor: Any?

    var body: some View {
        Button(settings.isRecordingHotkey ? "Type shortcut…" : settings.hotkey.display) {
            settings.isRecordingHotkey ? stop() : start()
        }
        .onDisappear { stop() }
    }

    private func start() {
        settings.isRecordingHotkey = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            MainActor.assumeIsolated {
                if event.keyCode == UInt16(kVK_Escape) {
                    stop()
                } else if let hotkey = Hotkey(event: event) {
                    settings.hotkey = hotkey
                    stop()
                }
            }
            return nil
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        settings.isRecordingHotkey = false
    }
}
