import AppKit
import SwiftUI

/// The panel's palette: gecko green is the one accent, ember marks overdue and priority.
enum Theme {
    static let accent = dynamic(0x2E9E62, 0x4CC985)
    static let accentInk = dynamic(0x1E7A48, 0x7FDDA8)
    static let accentSoft = dynamic(0x2E9E62, 0x4CC985, lightAlpha: 0.13, darkAlpha: 0.17)
    static let accentLine = dynamic(0x2E9E62, 0x4CC985, lightAlpha: 0.42, darkAlpha: 0.45)
    static let ember = dynamic(0xD6452E, 0xFF7C66)
    static let emberSoft = dynamic(0xD6452E, 0xFF7C66, lightAlpha: 0.11, darkAlpha: 0.14)
    static let fill = dynamic(0x000000, 0xFFFFFF, lightAlpha: 0.045, darkAlpha: 0.065)
    static let fill2 = dynamic(0x000000, 0xFFFFFF, lightAlpha: 0.08, darkAlpha: 0.11)
    static let fieldFocus = dynamic(0xFFFFFF, 0xFFFFFF, lightAlpha: 0.78, darkAlpha: 0.09)
    static let chipOn = dynamic(0xFFFFFF, 0xFFFFFF, lightAlpha: 1, darkAlpha: 0.15)
    static let toast = dynamic(0x1E211F, 0x464A48, lightAlpha: 0.94, darkAlpha: 0.96)
    static let label3 = dynamic(0x000000, 0xFFFFFF, lightAlpha: 0.31, darkAlpha: 0.3)

    static func rounded(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    private static func dynamic(_ light: UInt32, _ dark: UInt32, lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                ? NSColor(rgb: dark, alpha: darkAlpha) : NSColor(rgb: light, alpha: lightAlpha)
        })
    }
}

private extension NSColor {
    convenience init(rgb: UInt32, alpha: CGFloat) {
        self.init(srgbRed: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255,
                  blue: CGFloat(rgb & 0xFF) / 255, alpha: alpha)
    }
}
