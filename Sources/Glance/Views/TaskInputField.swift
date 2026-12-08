import GlanceCore
import SwiftUI

struct TaskInputField: View {
    @ObservedObject var vm: PanelViewModel
    var field: FocusState<PanelView.Field?>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: "plus").foregroundStyle(.secondary)
                TextField(vm.currentListIsWritable ? "Add a task…" : "This list is read-only", text: $vm.inputText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .focused(field, equals: .input)
                    .disabled(!vm.currentListIsWritable)
            }
            if let preview = vm.inputChips?.dueLabel {
                Label(preview, systemImage: "calendar")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 22)
            }
        }
    }
}
