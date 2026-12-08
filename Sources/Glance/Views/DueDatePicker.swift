import GlanceCore
import SwiftUI

struct DueDatePicker: View {
    @ObservedObject var vm: PanelViewModel
    let item: ReminderItem
    @State private var date: Date
    @State private var includeTime: Bool

    init(vm: PanelViewModel, item: ReminderItem) {
        self.vm = vm
        self.item = item
        _date = State(initialValue: item.due?.date ?? vm.defaultPickerDate)
        _includeTime = State(initialValue: item.due?.hasTime ?? false)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            DatePicker("", selection: $date, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
            Toggle("Time", isOn: $includeTime)
            if includeTime {
                DatePicker("", selection: $date, displayedComponents: .hourAndMinute)
                    .labelsHidden()
            }
            HStack {
                Spacer()
                Button("Cancel") { vm.datePickerID = nil }
                Button("Set") { vm.setCustomDue(id: item.id, date: date, includeTime: includeTime) }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(12)
        .frame(width: 240)
    }
}
