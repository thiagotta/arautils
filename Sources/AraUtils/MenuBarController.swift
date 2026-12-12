import AppKit
import AraPlatform

/// The menu bar item and its menu.
@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let permissions: Permissions
    private let showPermissions: () -> Void
    private var switcherRunning = false

    init(permissions: Permissions, showPermissions: @escaping () -> Void) {
        self.permissions = permissions
        self.showPermissions = showPermissions
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        let image = NSImage(systemSymbolName: "rectangle.on.rectangle", accessibilityDescription: "arautils")
        image?.isTemplate = true
        statusItem.button?.image = image
        statusItem.button?.toolTip = "arautils"

        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func update(switcherRunning: Bool) {
        self.switcherRunning = switcherRunning
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        permissions.refresh()
        menu.removeAllItems()

        if !permissions.accessibilityGranted {
            let status = NSMenuItem(title: "Switcher is off until Accessibility is allowed", action: nil, keyEquivalent: "")
            status.isEnabled = false
            menu.addItem(status)
            menu.addItem(.separator())
        }

        menu.addItem(item("Permissions…", #selector(openPermissions)))
        menu.addItem(item("About arautils", #selector(openAbout)))
        menu.addItem(.separator())
        menu.addItem(item("Quit arautils", #selector(quit), key: "q"))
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
            .applicationName: "arautils",
            .credits: NSAttributedString(
                string: "Small, fast utilities for macOS.",
                attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor]
            ),
        ])
    }

    @objc private func quit() { NSApp.terminate(nil) }
}
