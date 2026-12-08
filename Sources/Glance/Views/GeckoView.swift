import Combine
import SwiftUI

/// State the gecko window shows. Updated by GeckoController.
@MainActor
final class GeckoModel: ObservableObject {
    @Published var isHovering = false
    @Published var hasOverdue = false
    @Published var headline = ""
    @Published var detail: String?
}

/// Palette shared by the gecko and the panel's tuck button.
enum GeckoColor {
    static let leaf = Color(red: 0x74 / 255, green: 0xC3 / 255, blue: 0x65 / 255)
    static let spots = Color(red: 0x4F / 255, green: 0x9A / 255, blue: 0x45 / 255)
    static let lid = Color(red: 0x5F / 255, green: 0xAF / 255, blue: 0x53 / 255)
    static let belly = Color(red: 0xE6 / 255, green: 0xF4 / 255, blue: 0xC9 / 255)
    static let eye = Color(red: 0x1D / 255, green: 0x2B / 255, blue: 0x1C / 255)
    static let blush = Color(red: 0xF4 / 255, green: 0xA7 / 255, blue: 0xA0 / 255)
    static let alert = Color(red: 0xE5 / 255, green: 0x48 / 255, blue: 0x4D / 255)
}

/// A path drawn in the gecko's 64×64 design space.
private struct DesignPath: Shape {
    let build: @Sendable (inout Path) -> Void
    func path(in rect: CGRect) -> Path {
        var p = Path()
        build(&p)
        return p.applying(CGAffineTransform(scaleX: rect.width / 64, y: rect.height / 64))
    }
}

/// The mascot: a small green gecko that blinks, perks up and wags its tail on hover.
struct GeckoView: View {
    @ObservedObject var model: GeckoModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var blinking = false
    @State private var wag = false
    private let blinkTimer = Timer.publish(every: 5.5, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            gecko
                .scaleEffect(model.isHovering && !reduceMotion ? 1.08 : 1, anchor: UnitPoint(x: 0.5, y: 0.62))
                .offset(y: model.isHovering && !reduceMotion ? -3 : 0)
                .animation(.spring(response: 0.3, dampingFraction: 0.55), value: model.isHovering)
            if model.hasOverdue {
                Circle()
                    .fill(GeckoColor.alert)
                    .overlay(Circle().stroke(.white, lineWidth: 2))
                    .frame(width: 12, height: 12)
                    .position(x: 52 * scale, y: 10 * scale)
            }
        }
        .frame(width: 60, height: 60)
        .shadow(color: Color(red: 0.12, green: 0.16, blue: 0.08).opacity(0.35), radius: 5, y: 4)
        .onReceive(blinkTimer) { _ in blink() }
        .onChange(of: model.isHovering) { _, hovering in
            guard !reduceMotion else { return }
            if hovering {
                withAnimation(.easeInOut(duration: 0.35).repeatForever(autoreverses: true)) { wag = true }
            } else {
                withAnimation(.easeOut(duration: 0.2)) { wag = false }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Glance. \(model.headline)")
    }

    private var scale: CGFloat { 60 / 64 }

    private func blink() {
        guard !reduceMotion else { return }
        withAnimation(.easeIn(duration: 0.07)) { blinking = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            withAnimation(.easeOut(duration: 0.09)) { blinking = false }
        }
    }

    private func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) -> some View {
        Circle().fill(color).frame(width: 2 * r * scale, height: 2 * r * scale).position(x: x * scale, y: y * scale)
    }

    private func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ color: Color) -> some View {
        Ellipse().fill(color).frame(width: 2 * rx * scale, height: 2 * ry * scale).position(x: x * scale, y: y * scale)
    }

    private func limb(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) -> some View {
        DesignPath { p in
            p.move(to: CGPoint(x: x1, y: y1))
            p.addLine(to: CGPoint(x: x2, y: y2))
        }
        .stroke(GeckoColor.leaf, style: StrokeStyle(lineWidth: 5 * scale, lineCap: .round))
    }

    private var gecko: some View {
        ZStack {
            DesignPath { p in
                p.move(to: CGPoint(x: 35, y: 48))
                p.addCurve(to: CGPoint(x: 56, y: 48), control1: CGPoint(x: 41, y: 57), control2: CGPoint(x: 54, y: 57))
                p.addCurve(to: CGPoint(x: 47.5, y: 45.5), control1: CGPoint(x: 57.5, y: 41), control2: CGPoint(x: 48.5, y: 39.5))
                p.addCurve(to: CGPoint(x: 51.5, y: 47), control1: CGPoint(x: 47, y: 48.5), control2: CGPoint(x: 50.5, y: 49.5))
            }
            .stroke(GeckoColor.leaf, style: StrokeStyle(lineWidth: 4.5 * scale, lineCap: .round))
            .rotationEffect(.degrees(wag ? 14 : 0), anchor: UnitPoint(x: 34 / 64, y: 48 / 64))

            limb(22, 32, 12, 28)
            limb(42, 32, 52, 28)
            limb(24, 46, 14, 51)
            limb(40, 46, 50, 51)
            dot(10.5, 27, 2.6, GeckoColor.leaf)
            dot(53.5, 27, 2.6, GeckoColor.leaf)
            dot(12.5, 52, 2.6, GeckoColor.leaf)
            dot(51.5, 52, 2.6, GeckoColor.leaf)

            oval(32, 39, 11, 12, GeckoColor.leaf)
            oval(32, 41, 6.5, 8, GeckoColor.belly)
            dot(27, 35, 1.4, GeckoColor.spots)
            dot(37.5, 37, 1.2, GeckoColor.spots)
            dot(29, 46, 1.1, GeckoColor.spots)

            oval(32, 21, 15, 12.5, GeckoColor.leaf)
            dot(24.5, 18.5, 5.6, .white)
            dot(39.5, 18.5, 5.6, .white)
            dot(25.2, 19.2, 3.4, GeckoColor.eye)
            dot(38.8, 19.2, 3.4, GeckoColor.eye)
            dot(26.4, 17.8, 1.2, .white)
            dot(40, 17.8, 1.2, .white)
            eyelid(x: 24.5)
            eyelid(x: 39.5)
            oval(21, 26, 2.6, 1.5, GeckoColor.blush.opacity(0.8))
            oval(43, 26, 2.6, 1.5, GeckoColor.blush.opacity(0.8))
            DesignPath { p in
                p.move(to: CGPoint(x: 28.5, y: 26.5))
                p.addQuadCurve(to: CGPoint(x: 35.5, y: 26.5), control: CGPoint(x: 32, y: 29.5))
            }
            .stroke(GeckoColor.eye, style: StrokeStyle(lineWidth: 1.4 * scale, lineCap: .round))
        }
        .frame(width: 60, height: 60)
    }

    private func eyelid(x: CGFloat) -> some View {
        Circle()
            .fill(GeckoColor.lid)
            .frame(width: 11.2 * scale, height: 11.2 * scale)
            .scaleEffect(x: 1, y: blinking ? 1 : 0.001, anchor: .top)
            .position(x: x * scale, y: 18.5 * scale)
    }
}

/// The "3 left today" bubble shown next to the gecko on hover.
struct GeckoBubbleView: View {
    @ObservedObject var model: GeckoModel

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(model.headline).font(.system(size: 12, weight: .semibold))
            if let detail = model.detail {
                Text(detail).font(.system(size: 11, weight: .medium)).foregroundStyle(GeckoColor.alert)
            }
        }
        .foregroundStyle(Color(white: 0.11))
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 10).fill(.white))
        .shadow(color: .black.opacity(0.2), radius: 8, y: 4)
        .padding(10)
        .fixedSize()
    }
}

/// Small gecko head for the panel's tuck button.
struct GeckoHead: View {
    var body: some View {
        ZStack {
            Ellipse().fill(GeckoColor.leaf).frame(width: 12, height: 10).offset(y: -1)
            HStack(spacing: 2.6) {
                ForEach(0..<2, id: \.self) { _ in
                    Circle().fill(.white).frame(width: 3.6, height: 3.6)
                        .overlay(Circle().fill(GeckoColor.eye).frame(width: 1.8, height: 1.8))
                }
            }
            .offset(y: -2.5)
        }
        .frame(width: 16, height: 14)
    }
}
