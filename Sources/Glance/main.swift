import AppKit
import GlanceCore
import SwiftUI

// Temporary: shows PanelView with fake data so the views can be checked before the app shell exists.
MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    let store = FakeReminderStore(
        lists: [ReminderList(id: "inbox", title: "Inbox", colorHex: "#007AFF"),
                ReminderList(id: "long", title: "Long Term", colorHex: "#FF9500")],
        reminders: [
            ReminderItem(id: "1", title: "Submit assignment", listID: "long",
                         due: .day(Date().addingTimeInterval(-86_400), calendar: .current)),
            ReminderItem(id: "2", title: "Call bank", listID: "inbox",
                         due: DueDate(date: Date().addingTimeInterval(3_600), hasTime: true)),
            ReminderItem(id: "3", title: "Buy groceries", listID: "inbox", due: .day(Date(), calendar: .current)),
        ],
        defaultListID: "inbox")
    let settings = AppSettings(defaults: UserDefaults(suiteName: "glance-preview")!)
    settings.tabListIDs = ["long"]
    let vm = PanelViewModel(store: store, settings: settings)
    let window = NSWindow(contentRect: NSRect(x: 200, y: 200, width: 340, height: 420),
                          styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
    window.contentView = NSHostingView(rootView: PanelView(vm: vm))
    window.makeKeyAndOrderFront(nil)
    app.activate()
    app.run()
}
