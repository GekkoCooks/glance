import AppKit
import Combine
import GlanceCore
import SwiftUI

@MainActor
final class PanelController {
    let panel = FloatingPanel(contentRect: NSRect(x: 0, y: 0, width: 340, height: 420))
    private let vm: PanelViewModel
    private var keyMonitor: Any?
    private var screenObserver: NSObjectProtocol?
    var onOpenSettings: (() -> Void)?
    let gecko = GeckoController()
    private(set) var mode: PanelMode = .hidden
    var onModeChange: ((PanelMode) -> Void)?
    private var frameObservers: [NSObjectProtocol] = []
    private var geckoObserver: AnyCancellable?
    private var placing = false
    private static let frameName = "GlancePanel"

    init(vm: PanelViewModel) {
        self.vm = vm

        let effect = NSVisualEffectView()
        effect.material = .popover
        effect.blendingMode = .behindWindow
        effect.state = .active
        let host = NSHostingView(rootView: PanelView(vm: vm))
        host.sizingOptions = []   // the user sizes the window, not SwiftUI
        host.safeAreaRegions = []  // the title bar is invisible; don't leave a gap for it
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

        vm.onRequestHide = { [weak self] in self?.handle(.escape) }
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.screensChanged() }
        }
        installKeyMonitor()

        gecko.onClick = { [weak self] in self?.handle(.geckoClicked) }
        gecko.onMoved = { [weak self] anchor in self?.vm.settings.geckoAnchor = anchor }
        for name in [NSWindow.didMoveNotification, NSWindow.didResizeNotification] {
            frameObservers.append(NotificationCenter.default.addObserver(forName: name, object: panel, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.panelFrameChanged() }
            })
        }
        geckoObserver = vm.objectWillChange.sink { [weak self] _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.refreshGecko() } }
        }
        refreshGecko()
    }

    /// Applies a user action (hotkey, Esc, gecko click, menu bar…) to the panel/gecko state.
    func handle(_ event: PresentationEvent) {
        let next = Presentation.next(mode, event, panelIsKey: panel.isKeyWindow)
        if next == .expanded, mode == .expanded {
            // Open but not focused: take focus instead of tucking.
            vm.requestInputFocus()
            panel.makeKey()
            return
        }
        apply(next)
    }

    func apply(_ next: PanelMode) {
        let previous = mode
        mode = next
        switch next {
        case .expanded: expand()
        case .tucked: tuck(animated: previous == .expanded)
        case .hidden:
            closePanel(animated: false)
            gecko.hide()
        }
        onModeChange?(next)
    }

    /// The shared top-right corner of the panel and the gecko.
    private var anchor: CGPoint {
        if let a = vm.settings.geckoAnchor,
           NSScreen.screens.contains(where: { $0.frame.insetBy(dx: -1, dy: -1).contains(a) }) {
            return a
        }
        return GeckoGeometry.anchor(ofPanel: panel.frame)
    }

    private func visibleFrame(for point: CGPoint) -> CGRect {
        (NSScreen.screens.first { $0.frame.insetBy(dx: -1, dy: -1).contains(point) } ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame
    }

    private var animate: Bool { !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    private func expand() {
        gecko.hide()
        let a = anchor
        placing = true
        panel.setFrame(GeckoGeometry.panelFrame(anchor: a, size: panel.frame.size, in: visibleFrame(for: a)), display: false)
        placing = false
        vm.panelDidShow()
        panel.alphaValue = animate ? 0 : 1
        panel.orderFrontRegardless()
        panel.makeKey()
        if animate {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.18
                panel.animator().alphaValue = 1
            }
        }
    }

    private func tuck(animated: Bool) {
        let a = anchor
        closePanel(animated: animated)
        gecko.show(anchor: a, in: visibleFrame(for: a))
    }

    private func closePanel(animated: Bool) {
        if vm.editingID != nil { vm.cancelEdit() }
        vm.datePickerID = nil
        guard panel.isVisible else { return }
        guard animated, animate else {
            panel.orderOut(nil)
            return
        }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.15
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.mode != .expanded else { return }
                self.panel.orderOut(nil)
                self.panel.alphaValue = 1
            }
        })
    }

    private func panelFrameChanged() {
        guard !placing, mode == .expanded, panel.isVisible else { return }
        vm.settings.geckoAnchor = GeckoGeometry.anchor(ofPanel: panel.frame)
    }

    private func screensChanged() {
        ensureOnScreen()
        if mode == .tucked { gecko.show(anchor: anchor, in: visibleFrame(for: anchor)) }
    }

    private func refreshGecko() {
        gecko.update(headline: vm.geckoHeadline, detail: vm.geckoDetail, hasOverdue: vm.hasOverdue)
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
