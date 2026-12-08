import CoreGraphics

/// Placement for the panel and the gecko. They share one anchor: the panel's top-right corner,
/// which is also the gecko's top-right corner. AppKit coordinates (origin bottom-left).
public enum GeckoGeometry {
    public static let geckoSize: CGFloat = 60

    public static func panelFrame(anchor: CGPoint, size: CGSize, in visible: CGRect) -> CGRect {
        clamp(CGRect(x: anchor.x - size.width, y: anchor.y - size.height, width: size.width, height: size.height), in: visible)
    }

    public static func geckoFrame(anchor: CGPoint, in visible: CGRect) -> CGRect {
        clamp(CGRect(x: anchor.x - geckoSize, y: anchor.y - geckoSize, width: geckoSize, height: geckoSize), in: visible)
    }

    public static func anchor(ofPanel frame: CGRect) -> CGPoint {
        CGPoint(x: frame.maxX, y: frame.maxY)
    }

    /// The hover bubble sits to the left of the gecko, or to its right when there's no room.
    public static func bubbleFrame(size: CGSize, beside gecko: CGRect, in visible: CGRect) -> CGRect {
        var x = gecko.minX - size.width - 6
        if x < visible.minX { x = gecko.maxX + 6 }
        return clamp(CGRect(x: x, y: gecko.midY - size.height / 2, width: size.width, height: size.height), in: visible)
    }

    static func clamp(_ rect: CGRect, in visible: CGRect) -> CGRect {
        var r = rect
        r.origin.x = min(max(r.minX, visible.minX), visible.maxX - r.width)
        r.origin.y = min(max(r.minY, visible.minY), visible.maxY - r.height)
        return r
    }
}
