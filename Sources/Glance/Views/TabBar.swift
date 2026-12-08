import GlanceCore
import SwiftUI

struct TabBar: View {
    @ObservedObject var vm: PanelViewModel

    var body: some View {
        HStack(spacing: 4) {
            tabs
            Button { vm.onRequestHide?() } label: {
                GeckoHead()
                    .frame(width: 26, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Tuck into the gecko (Esc)")
            .accessibilityLabel("Tuck into the gecko")
        }
    }

    private var tabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(vm.tabs) { info in
                    Button { vm.selectTab(info.tab) } label: {
                        HStack(spacing: 4) {
                            Text(info.title)
                            if let badge = info.badge, badge > 0 {
                                Text("\(badge)").monospacedDigit().foregroundStyle(.secondary)
                            }
                        }
                        .font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(vm.currentTab == info.tab ? Color.primary.opacity(0.12) : .clear))
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
