import GlanceCore
import SwiftUI

struct TaskContextMenu: View {
    @ObservedObject var vm: PanelViewModel
    let row: TaskRow

    var body: some View {
        if row.isCompleted {
            Button("Mark as Not Done") { vm.setCompleted(id: row.id, false) }
        } else {
            Button("Reschedule…") { vm.openReschedule(id: row.id) }
                .keyboardShortcut("d", modifiers: [])
            Button("Pick Date & Time…") { vm.datePickerID = row.id }
            Button("Remove Date") { vm.applyPreset(.none, id: row.id) }
                .disabled(row.item.due == nil)
            if row.hasNotes {
                Button(vm.peekID == row.id ? "Hide Notes" : "Show Notes") { vm.togglePeek(id: row.id) }
                    .keyboardShortcut(.rightArrow, modifiers: [])
            }
            Menu("Priority") {
                ForEach([(0, "None"), (Priority.low, "Low  !"), (Priority.medium, "Medium  !!"), (Priority.high, "High  !!!")],
                        id: \.0) { value, name in
                    Button { vm.setPriority(id: row.id, value) } label: {
                        if Priority.mark(row.item.priority) == Priority.mark(value) {
                            Label(name, systemImage: "checkmark")
                        } else {
                            Text(name)
                        }
                    }
                }
            }
        }
        Divider()
        Section("Move to") {
            ForEach(vm.moveTargets) { list in
                Button { vm.move(id: row.id, toList: list.id) } label: {
                    if list.id == row.item.listID {
                        Label(list.title, systemImage: "checkmark")
                    } else {
                        Text(list.title)
                    }
                }
            }
        }
        Divider()
        Button("Delete", role: .destructive) { vm.deleteItem(id: row.id) }
            .keyboardShortcut(.delete, modifiers: .command)
    }
}
