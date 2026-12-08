import AppKit
import GlanceCore
import SwiftUI

/// The gecko window (the panel's minimized form) and its hover bubble.
@MainActor
final class GeckoController {
    let model = GeckoModel()
    private let window: NSPanel
    private let bubble: NSPanel
    private let bubbleHost: NSHostingView<GeckoBubbleView>
    var onClick: (() -> Void)?
    /// Called with the gecko's new top-right corner after a drag.
    var onMoved: ((CGPoint) -> Void)?

    init() {
        window = Self.makeFloatingPanel(size: NSSize(width: GeckoGeometry.geckoSize, height: GeckoGeometry.geckoSize))
        let host = NSHostingView(rootView: GeckoView(model: model))
        host.sizingOptions = []
        let mouse = GeckoMouseView()
        let container = NSView(frame: window.contentRect(forFrameRect: window.frame))
        for view in [host, mouse] as [NSView] {
            view.frame = container.bounds
            view.autoresizingMask = [.width, .height]
            container.addSubview(view)
        }
        window.contentView = container

        bubbleHost = NSHostingView(rootView: GeckoBubbleView(model: model))
        bubble = Self.makeFloatingPanel(size: bubbleHost.fittingSize)
        bubble.ignoresMouseEvents = true
        bubble.contentView = bubbleHost

        mouse.onHover = { [weak self] hovering in self?.setHovering(hovering) }
        mouse.onClick = { [weak self] in self?.onClick?() }
        mouse.onDragEnded = { [weak self] in
            guard let self else { return }
            self.onMoved?(GeckoGeometry.anchor(ofPanel: self.window.frame))
        }
    }

    var isVisible: Bool { window.isVisible }

    func show(anchor: CGPoint, in visible: CGRect) {
        window.setFrame(GeckoGeometry.geckoFrame(anchor: anchor, in: visible), display: true)
        window.alphaValue = 1
        window.orderFrontRegardless()
    }

    func hide() {
        setHovering(false)
        window.orderOut(nil)
    }

    func update(headline: String, detail: String?, hasOverdue: Bool) {
        model.headline = headline
        model.detail = detail
        model.hasOverdue = hasOverdue
        if bubble.isVisible { placeBubble() }
    }

    private func setHovering(_ hovering: Bool) {
        model.isHovering = hovering
        if hovering, window.isVisible {
            placeBubble()
            bubble.orderFrontRegardless()
        } else {
            bubble.orderOut(nil)
        }
    }

    private func placeBubble() {
        let size = bubbleHost.fittingSize
        let visible = (window.screen ?? NSScreen.main)?.visibleFrame ?? window.frame
        // The bubble view has 10 pt of padding for its shadow; let that overlap the gap.
        var frame = GeckoGeometry.bubbleFrame(size: size, beside: window.frame, in: visible)
        frame.origin.x += frame.minX < window.frame.minX ? 10 : -10
        bubble.setFrame(frame, display: true)
    }

    private static func makeFloatingPanel(size: NSSize) -> NSPanel {
        let panel = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        return panel
    }
}

/// Handles the gecko's mouse: hover, click, and dragging the window.
private final class GeckoMouseView: NSView {
    var onHover: ((Bool) -> Void)?
    var onClick: (() -> Void)?
    var onDragEnded: (() -> Void)?
    private var start: (mouse: NSPoint, origin: NSPoint)?
    private var moved = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    override func mouseEntered(with event: NSEvent) { onHover?(true) }
    override func mouseExited(with event: NSEvent) { onHover?(false) }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        start = (NSEvent.mouseLocation, window.frame.origin)
        moved = false
        onHover?(false)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start, let window else { return }
        let now = NSEvent.mouseLocation
        let dx = now.x - start.mouse.x, dy = now.y - start.mouse.y
        if abs(dx) + abs(dy) > 3 { moved = true }
        guard moved else { return }
        var origin = NSPoint(x: start.origin.x + dx, y: start.origin.y + dy)
        if let visible = (window.screen ?? NSScreen.main)?.visibleFrame {
            origin.x = min(max(origin.x, visible.minX), visible.maxX - window.frame.width)
            origin.y = min(max(origin.y, visible.minY), visible.maxY - window.frame.height)
        }
        window.setFrameOrigin(origin)
    }

    override func mouseUp(with event: NSEvent) {
        defer { start = nil }
        if moved { onDragEnded?() } else { onClick?() }
    }
}
