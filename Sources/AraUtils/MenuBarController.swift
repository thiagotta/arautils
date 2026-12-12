import AppKit
import AraPlatform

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
    private let showPermissions: () -> Void

    init(permissions: Permissions, status: SetupStatus, showPermissions: @escaping () -> Void) {
        self.permissions = permissions
        self.status = status
        self.showPermissions = showPermissions
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        update(switcherRunning: false)

        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func update(switcherRunning: Bool) {
        statusItem.button?.image = MenuBarIcon.image(switcherRunning: switcherRunning)
        statusItem.button?.toolTip = MenuBarIcon.description(switcherRunning: switcherRunning)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        permissions.refresh()
        menu.removeAllItems()

        if !status.isSwitcherRunning {
            let reason = permissions.accessibilityGranted
                ? "Switcher is off: ⌥⇥ is not available" : "Switcher is off until Accessibility is allowed"
            let line = NSMenuItem(title: reason, action: nil, keyEquivalent: "")
            line.isEnabled = false
            menu.addItem(line)
            menu.addItem(.separator())
        }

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
