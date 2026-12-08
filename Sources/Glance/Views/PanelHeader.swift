import GlanceCore
import SwiftUI

/// Day and date, today's progress, and the button that tucks the panel into the gecko.
struct PanelHeader: View {
    @ObservedObject var vm: PanelViewModel

    var body: some View {
        HStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Date.now, format: .dateTime.weekday(.wide))
                    .font(Theme.rounded(15, .semibold))
                Text(Date.now, format: .dateTime.month(.abbreviated).day())
                    .font(Theme.rounded(12.5))
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            Spacer(minLength: 4)
            ProgressButton(vm: vm)
            MinimizeButton { vm.onRequestHide?() }
        }
        .padding(.leading, 15)
        .padding(.trailing, 8)
        .padding(.top, 8)
        .frame(height: 38)
        .background(WindowDragHandle())
    }
}

private struct ProgressButton: View {
    @ObservedObject var vm: PanelViewModel
    @State private var hovering = false

    var body: some View {
        let p = vm.progress
        Button {
            if p.done > 0 { vm.doneOpen.toggle() }
        } label: {
            HStack(spacing: 6) {
                ZStack {
                    Circle().stroke(Theme.fill2, lineWidth: 2.4)
                    Circle()
                        .trim(from: 0, to: p.fraction)
                        .stroke(Theme.accent, style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: 15, height: 15)
                .animation(.snappy, value: p.fraction)
                Text(p.left > 0 ? "\(p.left) left" : "All done")
                    .font(Theme.rounded(12, .semibold))
                    .monospacedDigit()
                    .foregroundStyle(p.left > 0 ? AnyShapeStyle(.secondary) : AnyShapeStyle(Theme.accentInk))
            }
            .padding(.leading, 5)
            .padding(.trailing, 8)
            .frame(height: 24)
            .background(Capsule().fill(hovering ? Theme.fill : .clear))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(p.done > 0 ? "\(p.done) of \(p.total) done today. Click to show Done today." : "\(p.left) left today")
        .accessibilityLabel("\(p.done) of \(p.total) done today")
    }
}

/// A minus that turns into the gecko peeking up on hover.
private struct MinimizeButton: View {
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(hovering ? Theme.fill2 : .clear)
                Capsule()
                    .fill(.secondary)
                    .frame(width: 10, height: 1.5)
                    .offset(y: hovering ? -7 : 0)
                    .opacity(hovering ? 0 : 1)
                GeckoHead()
                    .offset(y: hovering ? 1 : 14)
                    .opacity(hovering ? 1 : 0)
            }
            .frame(width: 24, height: 24)
            .clipShape(Circle())
            .contentShape(Circle())
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: hovering)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help("Tuck into the gecko (Esc or ⌘M)")
        .accessibilityLabel("Tuck into the gecko")
    }
}
