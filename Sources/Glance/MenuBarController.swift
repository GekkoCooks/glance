import AppKit
import Combine
import GlanceCore

@MainActor
final class MenuBarController: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let vm: PanelViewModel
    private let onToggle: () -> Void
    private let onSettings: () -> Void
    private let isGeckoHidden: () -> Bool
    private let onToggleGecko: () -> Void
    private var cancellable: AnyCancellable?

    init(vm: PanelViewModel, onToggle: @escaping () -> Void, onSettings: @escaping () -> Void,
         isGeckoHidden: @escaping () -> Bool, onToggleGecko: @escaping () -> Void) {
        self.vm = vm
        self.onToggle = onToggle
        self.onSettings = onSettings
        self.isGeckoHidden = isGeckoHidden
        self.onToggleGecko = onToggleGecko
        super.init()
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: "Glance")
            button.imagePosition = .imageLeading
            button.target = self
            button.action = #selector(clicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        cancellable = vm.objectWillChange.sink { [weak self] _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.updateCount() } }
        }
        updateCount()
    }

    private func updateCount() {
        let count = vm.todayCount
        item.button?.title = count > 0 ? " \(count)" : ""
    }

    @objc private func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showMenu()
        } else {
            onToggle()
        }
    }

    private func showMenu() {
        let menu = NSMenu()
        let gecko = NSMenuItem(title: isGeckoHidden() ? "Show Gecko" : "Hide Gecko", action: #selector(toggleGecko), keyEquivalent: "")
        gecko.target = self
        menu.addItem(gecko)
        menu.addItem(.separator())
        let settings = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit Glance", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }

    @objc private func openSettings() { onSettings() }
    @objc private func toggleGecko() { onToggleGecko() }
    @objc private func quit() { NSApp.terminate(nil) }
}
