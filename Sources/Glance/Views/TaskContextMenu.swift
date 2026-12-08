import GlanceCore
import SwiftUI

struct TaskContextMenu: View {
    @ObservedObject var vm: PanelViewModel
    let row: TaskRow

    var body: some View {
        Menu("Due") {
            Button("Today") { vm.applyPreset(.today, id: row.id) }
            Button("Tomorrow") { vm.applyPreset(.tomorrow, id: row.id) }
            Button("Next Week") { vm.applyPreset(.nextWeek, id: row.id) }
            Button("Pick Date & Time…") { vm.datePickerID = row.id }
            Divider()
            Button("Remove Date") { vm.applyPreset(.none, id: row.id) }
                .disabled(row.item.due == nil)
        }
        Menu("Move to") {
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
    }
}
