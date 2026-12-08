import AppKit
import Combine
import GlanceCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let settings = AppSettings()
    let store = EventKitReminderStore()
    lazy var vm = PanelViewModel(store: store, settings: settings)
    var panelController: PanelController!
    let hotkeys = HotkeyManager()
    var cancellables = Set<AnyCancellable>()
    private var observers: [NSObjectProtocol] = []
    private var clockTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        panelController = PanelController(vm: vm)
        hotkeys.onPress = { [weak self] in self?.panelController.toggle() }
        registerHotkey(settings.hotkey)
        settings.$hotkey.dropFirst()
            .sink { [weak self] hotkey in self?.registerHotkey(hotkey) }
            .store(in: &cancellables)
        observeClock()
        Task { await store.reload() }
        panelController.show()
    }

    func registerHotkey(_ hotkey: Hotkey) {
        settings.hotkeyConflict = !hotkeys.register(hotkey)
    }

    private func observeClock() {
        let refresh: @Sendable (Notification) -> Void = { [weak self] _ in
            MainActor.assumeIsolated { self?.vm.refreshClock() }
        }
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main, using: refresh))
        observers.append(center.addObserver(forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main, using: refresh))
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                Task { await self.store.reload() }
                self.vm.refreshClock()
            }
        })
        clockTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.vm.refreshClock() }
        }
    }
}
