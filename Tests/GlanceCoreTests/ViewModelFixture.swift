import Foundation
@testable import GlanceCore

final class TestClock {
    var now: Date
    init(_ now: Date) { self.now = now }
}

@MainActor
final class ManualScheduler: Scheduling {
    private(set) var pending: [(delay: TimeInterval, work: @MainActor () -> Void)] = []

    func after(_ seconds: TimeInterval, _ work: @escaping @MainActor () -> Void) {
        pending.append((seconds, work))
    }

    func runAll() {
        while !pending.isEmpty { runFirst() }
    }

    func runFirst() {
        guard !pending.isEmpty else { return }
        pending.removeFirst().work()
    }
}

@MainActor
struct Fixture {
    nonisolated static let inbox = ReminderList(id: "inbox", title: "Inbox", colorHex: "#007AFF")
    nonisolated static let long = ReminderList(id: "long", title: "Long Term", colorHex: "#FF9500")
    nonisolated static let shared = ReminderList(id: "shared", title: "Shared", colorHex: "#34C759", isWritable: false)

    let store: FakeReminderStore
    let settings: AppSettings
    let scheduler: ManualScheduler
    let clock: TestClock
    let vm: PanelViewModel

    init(reminders: [ReminderItem] = [], tabs: [String] = [],
         lists: [ReminderList] = [Fixture.inbox, Fixture.long, Fixture.shared],
         defaultListID: String? = "inbox") {
        let clock = TestClock(T.now)
        self.clock = clock
        store = FakeReminderStore(lists: lists, reminders: reminders, defaultListID: defaultListID)
        store.now = { clock.now }
        settings = AppSettings(defaults: UserDefaults(suiteName: "glance-tests-\(UUID().uuidString)")!)
        settings.tabListIDs = tabs
        scheduler = ManualScheduler()
        vm = PanelViewModel(store: store, settings: settings, calendar: T.calendar,
                            locale: Locale(identifier: "en_US"), scheduler: scheduler, clock: { clock.now })
    }
}
