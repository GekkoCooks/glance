import AppKit
import GlanceCore
import SwiftUI

@MainActor
final class PanelController {
    let panel = FloatingPanel(contentRect: NSRect(x: 0, y: 0, width: 340, height: 420))
    private let vm: PanelViewModel
    private var keyMonitor: Any?
    private var screenObserver: NSObjectProtocol?
    var onOpenSettings: (() -> Void)?
    private static let frameName = "GlancePanel"

    init(vm: PanelViewModel) {
        self.vm = vm

        let effect = NSVisualEffectView()
        effect.material = .popover
        effect.blendingMode = .behindWindow
        effect.state = .active
        let host = NSHostingView(rootView: PanelView(vm: vm))
        host.sizingOptions = []   // the user sizes the window, not SwiftUI
        host.translatesAutoresizingMaskIntoConstraints = false
        effect.addSubview(host)
        NSLayoutConstraint.activate([
            host.leadingAnchor.constraint(equalTo: effect.leadingAnchor),
            host.trailingAnchor.constraint(equalTo: effect.trailingAnchor),
            host.topAnchor.constraint(equalTo: effect.topAnchor),
            host.bottomAnchor.constraint(equalTo: effect.bottomAnchor),
        ])
        panel.contentView = effect

        if !panel.setFrameUsingName(Self.frameName) {
            panel.setFrame(Self.defaultFrame(), display: false)
        }
        panel.setFrameAutosaveName(Self.frameName)
        ensureOnScreen()

        vm.onRequestHide = { [weak self] in self?.hide() }
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.ensureOnScreen() }
        }
        installKeyMonitor()
    }

    /// Hotkey: hidden → show; visible but not focused → focus; focused → hide.
    func toggle() {
        if !panel.isVisible {
            show()
        } else if !panel.isKeyWindow {
            vm.requestInputFocus()
            panel.makeKey()
        } else {
            hide()
        }
    }

    /// Menu bar click: visible → hide, hidden → show.
    func toggleVisibility() {
        panel.isVisible ? hide() : show()
    }

    func show() {
        ensureOnScreen()
        vm.panelDidShow()
        panel.orderFrontRegardless()
        panel.makeKey()
    }

    func hide() {
        if vm.editingID != nil { vm.cancelEdit() }
        vm.datePickerID = nil
        panel.orderOut(nil)
    }

    static func defaultFrame() -> NSRect {
        let visible = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        let size = NSSize(width: 340, height: 420)
        return NSRect(x: visible.maxX - size.width - 12, y: visible.maxY - size.height - 12,
                      width: size.width, height: size.height)
    }

    private func ensureOnScreen() {
        let onScreen = NSScreen.screens.contains { screen in
            let overlap = screen.visibleFrame.intersection(panel.frame)
            return overlap.width >= 60 && overlap.height >= 40
        }
        if !onScreen { panel.setFrame(Self.defaultFrame(), display: true) }
    }

    private func installKeyMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            MainActor.assumeIsolated {
                guard let self, event.window === self.panel else { return event }
                return self.handle(event) ? nil : event
            }
        }
    }

    private func handle(_ event: NSEvent) -> Bool {
        // Don't steal Return/arrows from an input method that is composing text.
        if let textView = panel.firstResponder as? NSTextView, textView.hasMarkedText() { return false }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags == .command, event.charactersIgnoringModifiers == "," {
            onOpenSettings?()
            return true
        }
        guard let command = KeyCommand.from(keyCode: event.keyCode,
                                             characters: event.charactersIgnoringModifiers,
                                             command: flags.contains(.command),
                                             option: flags.contains(.option),
                                             shift: flags.contains(.shift),
                                             control: flags.contains(.control)) else { return false }
        return vm.handle(command)
    }
}
