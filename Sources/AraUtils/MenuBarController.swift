import AppKit
import AraCore
import AraPlatform
import CaptureCore
import Combine

/// The macaw's head in the menu bar, crossed out while the switcher is off.
enum MenuBarIcon {
    static let size = NSSize(width: 18, height: 18)

    static func description(switcherRunning: Bool) -> String {
        switcherRunning ? "AraUtils" : "AraUtils: window switching is off"
    }

    /// Snapshots and tests run outside the app bundle and say where the pictures are.
    static func image(switcherRunning: Bool, in directory: URL? = Bundle.main.resourceURL) -> NSImage? {
        let name = switcherRunning ? "MenuBarIcon" : "MenuBarIconOff"
        // An item without a picture would be invisible, so a symbol stands in for a missing file.
        let image = directory.flatMap { NSImage(contentsOf: $0.appendingPathComponent("\(name).pdf")) }
            ?? NSImage(systemSymbolName: switcherRunning ? "rectangle.on.rectangle" : "rectangle.on.rectangle.slash", accessibilityDescription: nil)
        image?.size = size
        image?.accessibilityDescription = description(switcherRunning: switcherRunning)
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
    private let search: () -> Void
    private let capture: (CaptureKind) -> Void
    private let showSettings: () -> Void
    private let showPermissions: () -> Void
    private let showAbout: () -> Void
    private var subscription: AnyCancellable?
    /// How many captures are pinned, and a way to close them all.
    var pinCount: () -> Int = { 0 }
    var closeAllPins: () -> Void = {}

    init(
        permissions: Permissions, status: SetupStatus, settings: SettingsStore,
        search: @escaping () -> Void, capture: @escaping (CaptureKind) -> Void, showSettings: @escaping () -> Void, showPermissions: @escaping () -> Void,
        showAbout: @escaping () -> Void
    ) {
        self.permissions = permissions
        self.status = status
        self.settings = settings
        self.search = search
        self.capture = capture
        self.showSettings = showSettings
        self.showPermissions = showPermissions
        self.showAbout = showAbout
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
        lines += status.unavailableCaptures.map { "\($0) is not available" }
        for line in lines {
            let item = NSMenuItem(title: line, action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        }
        if !lines.isEmpty { menu.addItem(.separator()) }

        if status.isSwitcherRunning {
            let search = item("Search Windows…", #selector(openSearch))
            search.subtitle = "Or press S in the switcher"
            menu.addItem(search)
            menu.addItem(.separator())
        }
        menu.addItem(item("Capture Area", #selector(captureArea), shortcut: settings.capture.shortcuts[.area]))
        menu.addItem(item("Capture Full Screen", #selector(captureFullScreen), shortcut: settings.capture.shortcuts[.fullScreen]))
        let previous = item("Capture Previous Area", #selector(capturePreviousArea), shortcut: settings.capture.shortcuts[.previousArea])
        // Without an action the menu shows it dimmed.
        if settings.capture.previousArea == nil { previous.action = nil }
        menu.addItem(previous)
        menu.addItem(item("Capture Text", #selector(captureText), shortcut: settings.capture.shortcuts[.text]))
        if pinCount() > 0 { menu.addItem(item("Close All Pins", #selector(closePins))) }
        menu.addItem(.separator())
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

    private func item(_ title: String, _ action: Selector, shortcut: KeyCombo?) -> NSMenuItem {
        let item = item(title, action, key: shortcut.flatMap(\.menuKey) ?? "")
        if let shortcut { item.keyEquivalentModifierMask = shortcut.modifiers.flags }
        return item
    }

    @objc private func captureArea() { capture(.area) }

    @objc private func captureFullScreen() { capture(.fullScreen) }

    @objc private func capturePreviousArea() { capture(.previousArea) }
    @objc private func captureText() { capture(.text) }
    @objc private func closePins() { closeAllPins() }

    @objc private func openSearch() { search() }

    @objc private func openSettings() { showSettings() }

    @objc private func openPermissions() { showPermissions() }

    @objc private func openAbout() { showAbout() }

    @objc private func quit() { NSApp.terminate(nil) }
}

extension KeyCombo {
    /// How a menu names the key; nil for keys a menu cannot show.
    @MainActor var menuKey: String? {
        let symbol = KeyNames.symbol(keyCode)
        if symbol.hasPrefix("F"), let number = Int(symbol.dropFirst()), let scalar = Unicode.Scalar(NSF1FunctionKey + number - 1) {
            return String(Character(scalar))
        }
        switch symbol {
        case "⇥": return "\t"
        case "Space": return " "
        case "↩": return "\r"
        // The other symbols stand for keys that type nothing.
        default: return symbol.count == 1 && symbol.unicodeScalars.allSatisfy { !(0x2190...0x23FF).contains($0.value) } ? symbol.lowercased() : nil
        }
    }
}

extension Modifiers {
    var flags: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if contains(.command) { flags.insert(.command) }
        if contains(.option) { flags.insert(.option) }
        if contains(.control) { flags.insert(.control) }
        if contains(.shift) { flags.insert(.shift) }
        return flags
    }
}

/// The menu bar while a window of AraUtils is in front.
@MainActor
enum MainMenu {
    static func make(target: AnyObject, settings: Selector, about: Selector) -> NSMenu {
        let app = NSMenu(title: "AraUtils")
        app.addItem(withTitle: "About AraUtils", action: about, keyEquivalent: "").target = target
        app.addItem(.separator())
        let settingsItem = app.addItem(withTitle: "Settings…", action: settings, keyEquivalent: ",")
        settingsItem.target = target
        app.addItem(.separator())
        app.addItem(withTitle: "Hide AraUtils", action: #selector(NSApplication.hide), keyEquivalent: "h")
        app.addItem(withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications), keyEquivalent: "h")
            .keyEquivalentModifierMask = [.command, .option]
        app.addItem(withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(withTitle: "Quit AraUtils", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z").keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Delete", action: #selector(NSText.delete(_:)), keyEquivalent: "")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let window = NSMenu(title: "Window")
        window.addItem(withTitle: "Close", action: #selector(NSWindow.performClose), keyEquivalent: "w")

        let main = NSMenu()
        for menu in [app, edit, window] {
            let item = main.addItem(withTitle: menu.title, action: nil, keyEquivalent: "")
            item.submenu = menu
        }
        // Lists the open windows.
        NSApp.windowsMenu = window
        return main
    }
}
