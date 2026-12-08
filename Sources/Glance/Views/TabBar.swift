import GlanceCore
import SwiftUI

struct TabBar: View {
    @ObservedObject var vm: PanelViewModel

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 2) {
                ForEach(Array(vm.tabs.enumerated()), id: \.element.id) { index, info in
                    TabChip(info: info, isSelected: vm.currentTab == info.tab, shortcut: index < 9 ? "⌘\(index + 1)" : nil) {
                        vm.selectTab(info.tab)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 2)
        }
        // Fade the edges so tabs that run off the side are visibly cut, not clipped.
        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.03),
                                     .init(color: .black, location: 0.9), .init(color: .clear, location: 1)],
                             startPoint: .leading, endPoint: .trailing))
        .background(WindowDragHandle())
    }
}

private struct TabChip: View {
    let info: TabInfo
    let isSelected: Bool
    let shortcut: String?
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let hex = info.colorHex {
                    Circle().fill(Color(hex: hex)).frame(width: 7, height: 7)
                }
                Text(info.title)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(isSelected || hovering ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                if let badge = info.badge, badge > 0 {
                    Text("\(badge)")
                        .font(Theme.rounded(11, .semibold))
                        .monospacedDigit()
                        .foregroundStyle(info.tab == .today ? Theme.accentInk : Theme.label3)
                }
            }
            .lineLimit(1)
            .padding(.horizontal, 9)
            .frame(height: 25)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(isSelected ? Theme.chipOn : (hovering ? Theme.fill : .clear))
                    .shadow(color: .black.opacity(isSelected ? 0.14 : 0), radius: 1, y: 0.5)
            )
            .contentShape(RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(shortcut.map { "\(info.title) (\($0))" } ?? info.title)
    }
}
