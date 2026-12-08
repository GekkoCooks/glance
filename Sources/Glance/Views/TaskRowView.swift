import GlanceCore
import SwiftUI

struct TaskRowView: View {
    @ObservedObject var vm: PanelViewModel
    let row: TaskRow
    var field: FocusState<PanelView.Field?>.Binding

    var body: some View {
        HStack(spacing: 8) {
            Button { vm.toggleCompleted(id: row.id) } label: {
                Image(systemName: row.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 14))
                    .foregroundStyle(row.isCompleted ? Color.accentColor : Color.secondary)
            }
            .buttonStyle(.plain)

            Circle().fill(Color(hex: row.listColorHex)).frame(width: 6, height: 6)

            if vm.editingID == row.id {
                TextField("", text: $vm.editText)
                    .textFieldStyle(.plain)
                    .focused(field, equals: .edit)
            } else {
                Text(row.item.title)
                    .strikethrough(row.isCompleted)
                    .lineLimit(2)
            }

            Spacer(minLength: 4)

            if let label = row.label {
                Text(label)
                    .font(.system(size: 11))
                    .foregroundStyle(row.isOverdue ? Color.red : Color.secondary)
            }
        }
        .font(.system(size: 13))
        .opacity(row.isCompleted ? 0.45 : 1)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(vm.selectedID == row.id ? Color.accentColor.opacity(0.18) : .clear)
        )
        .padding(.horizontal, 4)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { vm.beginEdit(id: row.id) }
        .onTapGesture { vm.select(id: row.id) }
        .contextMenu { TaskContextMenu(vm: vm, row: row) }
        .popover(isPresented: Binding(
            get: { vm.datePickerID == row.id },
            set: { if !$0 { vm.datePickerID = nil } }
        )) {
            DueDatePicker(vm: vm, item: row.item)
        }
    }
}
