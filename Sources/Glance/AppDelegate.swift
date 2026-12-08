import AppKit
import Combine
import GlanceCore
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let settings = AppSettings()
    let store = EventKitReminderStore()
    lazy var vm = PanelViewModel(store: store, settings: settings)
    var panelController: PanelController!
    var menuBar: MenuBarController!
    lazy var settingsWindow = SettingsWindowController(settings: settings, vm: vm)
    let hotkeys = HotkeyManager()
    var cancellables = Set<AnyCancellable>()
    private var observers: [NSObjectProtocol] = []
    private var clockTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = EditMenu.makeMainMenu()
        panelController = PanelController(vm: vm)
        panelController.onOpenSettings = { [weak self] in self?.settingsWindow.show() }
        menuBar = MenuBarController(
            vm: vm,
            onToggle: { [weak self] in self?.panelController.handle(.menuBarClicked) },
            onSettings: { [weak self] in self?.settingsWindow.show() },
            isGeckoHidden: { [weak self] in self?.panelController.mode == .hidden },
            onToggleGecko: { [weak self] in
                guard let self else { return }
                self.panelController.handle(self.panelController.mode == .hidden ? .showGecko : .hideGecko)
            })

        hotkeys.onPress = { [weak self] in self?.panelController.handle(.hotkey) }
        registerHotkey(settings.hotkey)
        settings.$hotkey.dropFirst()
            .sink { [weak self] hotkey in self?.registerHotkey(hotkey) }
            .store(in: &cancellables)
        settings.$isRecordingHotkey.dropFirst()
            .sink { [weak self] recording in
                guard let self else { return }
                if recording { self.hotkeys.unregister() } else { self.registerHotkey(self.settings.hotkey) }
            }
            .store(in: &cancellables)

        setUpLoginItemOnce()
        observeClock()
        Task { await store.reload() }
        panelController.apply(.expanded)
    }

    func registerHotkey(_ hotkey: Hotkey) {
        settings.hotkeyConflict = !hotkeys.register(hotkey)
    }

    /// Spec: open at login is on by default. Register once; afterwards the Settings toggle owns it.
    private func setUpLoginItemOnce() {
        // Only the installed copy registers; dev builds in build/ must not become the login item.
        guard !settings.didSetUpLoginItem, Bundle.main.bundlePath.hasPrefix("/Applications/") else { return }
        try? SMAppService.mainApp.register()
        settings.didSetUpLoginItem = true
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
