import GlanceCore
import SwiftUI

struct PanelView: View {
    @ObservedObject var vm: PanelViewModel
    @FocusState private var field: Field?

    enum Field: Hashable { case input, edit }

    var body: some View {
        Group {
            switch vm.authorization {
            case .granted: content
            case .notDetermined: PermissionView(denied: false, onAllow: { vm.requestAccess() })
            case .denied: PermissionView(denied: true, onAllow: { vm.requestAccess() })
            }
        }
        .frame(minWidth: 260, maxWidth: .infinity, minHeight: 160, maxHeight: .infinity, alignment: .top)
        .tint(Theme.accent)
        .onAppear { field = Self.field(for: vm.focus) }
        .onChange(of: vm.focusRequest) { _, _ in field = Self.field(for: vm.focus) }
        .onChange(of: vm.focus) { _, newFocus in field = Self.field(for: newFocus) }
        .onChange(of: field) { _, newField in
            switch newField {
            case .input?: vm.textFieldFocused(.input)
            case .edit?: vm.textFieldFocused(.editing)
            case nil: break
            }
        }
    }

    static func field(for focus: PanelFocus) -> Field? {
        switch focus {
        case .input: return .input
        case .editing: return .edit
        case .list: return nil
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            PanelHeader(vm: vm)
            TabBar(vm: vm)
                .padding(.top, 4)
                .padding(.bottom, 2)
            TaskInputField(vm: vm, field: $field)
                .padding(.horizontal, 10)
                .padding(.top, 5)
                .padding(.bottom, 7)
            list
        }
        .overlay(alignment: .bottom) {
            if let toast = vm.toast {
                ToastView(toast: toast) { vm.performToastAction() }
                    .id(toast.id)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: vm.toast?.id)
    }

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    let sections = vm.sections
                    if sections.isEmpty {
                        EmptyStateView(vm: vm)
                    }
                    ForEach(sections) { section in
                        if let title = section.title {
                            SectionHeader(title: title, detail: section.detail)
                        }
                        ForEach(section.rows) { row in
                            TaskRowView(vm: vm, row: row, field: $field)
                                .id(row.id)
                                .transition(.asymmetric(insertion: .opacity,
                                                        removal: .opacity.combined(with: .scale(scale: 0.98, anchor: .top))))
                        }
                    }
                    DoneTodaySection(vm: vm, field: $field)
                }
                .padding(.top, 2)
                .padding(.bottom, vm.toast == nil ? 10 : 50)
            }
            .onChange(of: vm.selectedID) { _, id in
                if let id { withAnimation { proxy.scrollTo(id) } }
            }
        }
        .animation(.snappy(duration: 0.28), value: vm.rows.map(\.id))
        .animation(.snappy(duration: 0.28), value: vm.doneOpen)
    }
}

private struct SectionHeader: View {
    let title: String
    let detail: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(Theme.rounded(11.5, .semibold)).foregroundStyle(.secondary)
            Spacer()
            if let detail {
                Text(detail).font(Theme.rounded(11)).foregroundStyle(Theme.label3)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 11)
        .padding(.bottom, 3)
    }
}

/// "Done today", collapsed by default. Its rows can be unchecked.
private struct DoneTodaySection: View {
    @ObservedObject var vm: PanelViewModel
    var field: FocusState<PanelView.Field?>.Binding
    @State private var hovering = false

    var body: some View {
        let done = vm.doneToday
        if !done.isEmpty {
            Button { vm.doneOpen.toggle() } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 8.5, weight: .bold))
                        .rotationEffect(.degrees(vm.doneOpen ? 90 : 0))
                    Text("Done today")
                    Text("\(done.count)").monospacedDigit().foregroundStyle(Theme.accentInk)
                    Spacer()
                }
                .font(Theme.rounded(11.5, .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 8).fill(hovering ? Theme.fill : .clear))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
            .padding(.horizontal, 6)
            .padding(.top, 6)
            if vm.doneOpen {
                ForEach(done) { row in
                    TaskRowView(vm: vm, row: row, field: field, isStatic: true)
                        .id(row.id)
                        .transition(.opacity)
                }
            }
        }
    }
}

/// Shown when the current tab has nothing in it.
private struct EmptyStateView: View {
    @ObservedObject var vm: PanelViewModel
    @StateObject private var gecko = GeckoModel()

    var body: some View {
        VStack(spacing: 4) {
            GeckoView(model: gecko)
                .scaleEffect(0.9)
                .padding(.bottom, 4)
            Text(title).font(Theme.rounded(14, .semibold))
            if let subtitle {
                Text(subtitle).font(.system(size: 12.5)).foregroundStyle(.secondary)
            }
            if vm.currentTab == .today, vm.tomorrowCount > 0, vm.settings.showUpcoming {
                Button("Show tomorrow") { vm.showTomorrow() }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.accentInk)
                    .padding(.horizontal, 10)
                    .frame(height: 24)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Theme.accentSoft))
                    .padding(.top, 6)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 22)
        .padding(.bottom, 10)
        .padding(.horizontal, 18)
    }

    private var title: String {
        switch vm.currentTab {
        case .today: return "Nothing left for today"
        case .upcoming: return "Nothing in the next 7 days"
        case .list: return "Nothing in this list"
        }
    }

    private var subtitle: String? {
        guard vm.currentTab == .today else { return nil }
        let n = vm.tomorrowCount
        return n == 0 ? "Enjoy the quiet." : "Tomorrow has \(n) task\(n == 1 ? "" : "s")."
    }
}

private struct ToastView: View {
    let toast: Toast
    let action: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: toast.isError ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                .font(.system(size: 13))
                .foregroundStyle(toast.isError ? Color(hex: "#FF9A88") : Color(hex: "#8FE0B3"))
            Text(toast.message)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white)
                .lineLimit(2)
            Spacer(minLength: 4)
            if let title = toast.actionTitle {
                Button(title, action: action)
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color(hex: "#A9EBC4"))
                    .padding(.horizontal, 9)
                    .frame(height: 22)
                    .background(RoundedRectangle(cornerRadius: 6).fill(.white.opacity(0.13)))
            }
        }
        .padding(.leading, 11)
        .padding(.trailing, 5)
        .padding(.vertical, 5)
        .frame(minHeight: 32)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.toast))
        .shadow(color: .black.opacity(0.3), radius: 10, y: 6)
        .padding(10)
    }
}
