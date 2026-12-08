import GlanceCore
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var vm: PanelViewModel
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    private var tabbed: [ReminderList] {
        settings.tabListIDs.compactMap { id in vm.allLists.first { $0.id == id } }
    }
    private var others: [ReminderList] {
        vm.allLists.filter { !settings.tabListIDs.contains($0.id) }
    }

    var body: some View {
        List {
            Section("Shortcut") {
                HStack {
                    Text("Show / hide Glance")
                    Spacer()
                    HotkeyRecorder(settings: settings)
                }
                if settings.hotkeyConflict {
                    Text("Shortcut in use — choose another.").font(.callout).foregroundStyle(.red)
                }
            }
            Section("Tabs (Today is always first — drag to reorder)") {
                if tabbed.isEmpty {
                    Text("Tick a list below to give it a tab.").foregroundStyle(.secondary)
                }
                ForEach(tabbed) { list in listRow(list, isOn: true) }
                    .onMove { settings.moveTabs(fromOffsets: $0, toOffset: $1) }
            }
            Section("Other lists") {
                ForEach(others) { list in listRow(list, isOn: false) }
            }
            Section("General") {
                Toggle("Show the Upcoming tab (next 7 days)", isOn: $settings.showUpcoming)
                Toggle("Open at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in setLaunchAtLogin(on) }
                if let loginError {
                    Text(loginError).font(.callout).foregroundStyle(.red)
                }
            }
        }
        .frame(minWidth: 400, minHeight: 440)
    }

    private func listRow(_ list: ReminderList, isOn: Bool) -> some View {
        HStack {
            Circle().fill(Color(hex: list.colorHex)).frame(width: 8, height: 8)
            Text(list.title)
            if !list.isWritable { Text("read-only").font(.caption).foregroundStyle(.secondary) }
            Spacer()
            Toggle("", isOn: Binding(get: { isOn }, set: { settings.setTab(list.id, enabled: $0) }))
                .labelsHidden()
                .toggleStyle(.checkbox)
        }
    }

    private func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            loginError = error.localizedDescription
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}
