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
            TabBar(vm: vm)
                .padding(.horizontal, 10)
                .padding(.top, 10)
                .padding(.bottom, 4)
                .background(WindowDragHandle())
            TaskInputField(vm: vm, field: $field)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            Divider().opacity(0.5)
            if vm.rows.isEmpty {
                Text(vm.currentTab == .today ? "All clear for today." : "Nothing in this list.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(WindowDragHandle())
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(vm.rows) { row in
                                TaskRowView(vm: vm, row: row, field: $field).id(row.id)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .onChange(of: vm.selectedID) { _, id in
                        if let id { proxy.scrollTo(id) }
                    }
                }
            }
            if let message = vm.errorMessage {
                Text(message)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red.opacity(0.85))
            }
        }
        .animation(.easeOut(duration: 0.2), value: vm.rows.map(\.id))
    }
}
