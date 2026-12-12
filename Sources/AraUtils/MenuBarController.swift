import AppKit
import AraPlatform
import Combine

/// How the menu bar icon shows whether the switcher is on.
enum MenuBarIcon {
    static func symbol(switcherRunning: Bool) -> String {
        switcherRunning ? "rectangle.on.rectangle" : "rectangle.on.rectangle.slash"
    }

    static func description(switcherRunning: Bool) -> String {
        switcherRunning ? "AraUtils" : "AraUtils: window switching is off"
    }

    static func image(switcherRunning: Bool) -> NSImage? {
        let image = NSImage(
            systemSymbolName: symbol(switcherRunning: switcherRunning),
            accessibilityDescription: description(switcherRunning: switcherRunning)
        )
        image?.isTemplate = true
        return image
    }
}

/// The menu bar item and its menu.
@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let permissions: Permissions
    private let status: SetupStatus
    private let settings: SettingsStore
    private let showSettings: () -> Void
    private let showPermissions: () -> Void
    private var subscription: AnyCancellable?

    init(
        permissions: Permissions, status: SetupStatus, settings: SettingsStore,
        showSettings: @escaping () -> Void, showPermissions: @escaping () -> Void
    ) {
        self.permissions = permissions
        self.status = status
        self.settings = settings
        self.showSettings = showSettings
        self.showPermissions = showPermissions
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        update(switcherRunning: false)

        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        // Emits the current values immediately, then every change.
        subscription = settings.$showsMenuBarIcon.combineLatest(status.$isSwitcherRunning)
            .sink { [statusItem] isWanted, isRunning in
                // While switching is off the icon appears anyway: that needs attention.
                let isVisible = isWanted || !isRunning
                if statusItem.isVisible != isVisible { statusItem.isVisible = isVisible }
            }
    }

    func update(switcherRunning: Bool) {
        statusItem.button?.image = MenuBarIcon.image(switcherRunning: switcherRunning)
        statusItem.button?.toolTip = MenuBarIcon.description(switcherRunning: switcherRunning)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        permissions.refresh()
        menu.removeAllItems()

        var lines: [String] = []
        if !status.isSwitcherRunning {
            lines = [permissions.accessibilityGranted
                ? "Switcher is off: \(settings.switcher.shortcut.display) is not available" : "Switcher is off until Accessibility is allowed"]
        } else if let app = status.exceptedApp {
            lines = ["Shortcuts are off in \(app)"]
        } else {
            lines = status.unavailableShortcuts.map { "\($0) is not available" }
        }
        for line in lines {
            let item = NSMenuItem(title: line, action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        }
        if !lines.isEmpty { menu.addItem(.separator()) }

        menu.addItem(item("Settings…", #selector(openSettings), key: ","))
        menu.addItem(item("Permissions…", #selector(openPermissions)))
        menu.addItem(item("About AraUtils", #selector(openAbout)))
        menu.addItem(.separator())
        menu.addItem(item("Quit AraUtils", #selector(quit), key: "q"))
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func openSettings() { showSettings() }

    @objc private func openPermissions() { showPermissions() }

    @objc private func openAbout() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "AraUtils",
            .credits: NSAttributedString(
                string: "Small, fast utilities for macOS.",
                attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor]
            ),
        ])
    }

    @objc private func quit() { NSApp.terminate(nil) }
}

/// Never seen, because the app has no Dock icon, but ⌘W, ⌘Q and ⌘, in its windows come from here.
@MainActor
enum MainMenu {
    static func make(target: AnyObject, settings: Selector) -> NSMenu {
        let app = NSMenu(title: "AraUtils")
        let settingsItem = app.addItem(withTitle: "Settings…", action: settings, keyEquivalent: ",")
        settingsItem.target = target
        app.addItem(withTitle: "Quit AraUtils", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        let window = NSMenu(title: "Window")
        window.addItem(withTitle: "Close", action: #selector(NSWindow.performClose), keyEquivalent: "w")
        window.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize), keyEquivalent: "m")

        let main = NSMenu()
        for menu in [app, window] {
            let item = main.addItem(withTitle: menu.title, action: nil, keyEquivalent: "")
            item.submenu = menu
        }
        return main
    }
}
