import AppKit
import AraCore
import AraPlatform
import CaptureCore
import Combine
import LayoutCore
import SwitcherCore
import SwitcherPlatform

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let permissions = Permissions()
    private let switcher = SwitcherFeature()
    private let capture = CaptureFeature()
    private let layout = LayoutFeature()
    private let status = SetupStatus()
    private let settings = SettingsStore(defaults: .standard)
    private let recorder = ShortcutRecorder()
    private let browsers = BrowserAccess()
    private let windows = AppWindows()
    private var settingsWindow: SettingsWindowController?
    private var menuBar: MenuBarController?
    private var onboarding: OnboardingWindowController?
    private var aboutPanel: NSWindow?
    private var subscriptions: Set<AnyCancellable> = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        if anotherInstanceIsRunning() {
            Log.app.notice("Another copy of AraUtils is already running; quitting this one")
            NSApp.terminate(nil)
            return
        }

        NSApp.mainMenu = MainMenu.make(target: self, settings: #selector(openSettings), about: #selector(showAbout))
        menuBar = MenuBarController(
            permissions: permissions, status: status, settings: settings,
            search: { [weak self] in self?.switcher.search() },
            capture: { [weak self] in self?.capture.captureAfterMenu($0) },
            showSettings: { [weak self] in self?.showSettings() },
            showPermissions: { [weak self] in self?.showOnboarding() },
            showAbout: { [weak self] in self?.showAbout() }
        )
        capture.onEditorOpen = { [windows] in windows.show($0, as: "Edit Capture") }
        menuBar?.pinCount = { [capture] in capture.pins.count }
        menuBar?.closeAllPins = { [capture] in capture.pins.closeAll() }
        windows.onChange = { [weak self] in
            guard let self else { return }
            self.switcher.setOwnWindows(self.windows)
        }
        switcher.recoverShortcuts()
        connectLayout()
        connectSettings()
        startCapturing()
        permissions.startMonitoring()
        // Emits the current value immediately, then every change.
        permissions.$accessibilityGranted
            .removeDuplicates()
            .sink { [weak self] granted in self?.accessibilityChanged(granted) }
            .store(in: &subscriptions)

        if !switcher.isRunning || CommandLine.arguments.contains(LaunchIdentity.showSetupFlag) {
            showOnboarding()
        } else if hasConflict || (!settings.showsMenuBarIcon && !openedAtLogin()) {
            // Either the shortcut may no longer work, or nothing else would show that AraUtils opened.
            showSettings()
        }
    }

    /// Whether a shortcut may not work, which only the settings window explains.
    private var hasConflict: Bool {
        !switcher.unavailable.isEmpty || settings.switcher.shortcuts.values.contains { recorder.conflict(of: $0) != nil }
    }

    private func openedAtLogin() -> Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent, event.eventID == AEEventID(kAEOpenApplication) else { return false }
        return event.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
    }

    /// "Quit & Reopen" in System Settings quits the app but does not reliably open it again.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if quitRequestIsFromSystemSettings() {
            Log.app.info("System Settings asked to quit; opening again")
            LaunchIdentity.reopenAfterExit()
        }
        return .terminateNow
    }

    private func quitRequestIsFromSystemSettings() -> Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent,
              event.eventID == AEEventID(kAEQuitApplication),
              let sender = event.attributeDescriptor(forKeyword: AEKeyword(keySenderPIDAttr))?.int32Value, sender > 0
        else { return false }
        // The sender is an extension of System Settings. Its path identifies it even if macOS does
        // not list the extension as a running application.
        var buffer = [UInt8](repeating: 0, count: 4096)
        let length = Int(proc_pidpath(sender, &buffer, UInt32(buffer.count)))
        let path = String(decoding: buffer.prefix(max(0, length)), as: UTF8.self)
        Log.app.info("Quit requested by \(path, privacy: .public)")
        return path.hasPrefix("/System/Applications/System Settings.app/")
            || path.hasPrefix("/System/Library/ExtensionKit/Extensions/SecurityPrivacyExtension.appex/")
    }

    func applicationWillTerminate(_ notification: Notification) {
        layout.shortcuts.stop()
        layout.setDropZones(allowed: false, on: false)
        capture.stop()
        switcher.stop()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// The Dock icon was clicked, or the app opened while already running. Without an answer here it
    /// would look as if nothing happened.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        permissions.refresh()
        if windows.bringForward() { return false }
        if switcher.isRunning { showSettings() } else { showOnboarding() }
        return false
    }

    private func accessibilityChanged(_ granted: Bool) {
        if granted {
            if !switcher.start() {
                Log.app.error("The switcher could not start: its shortcut is unavailable")
            }
        } else {
            switcher.stop()
        }
        // They arrange the windows the switcher's catalog knows, so they need it running.
        if switcher.isRunning { layout.shortcuts.start(settings.layout.modifiers) } else { layout.shortcuts.stop() }
        layout.setDropZones(allowed: switcher.isRunning, on: settings.layout.dropZones)
        showStatus()
    }

    private func showStatus() {
        status.isSwitcherRunning = switcher.isRunning
        status.exceptedApp = switcher.exceptedApp
        status.unavailableShortcuts = SwitcherScope.allCases.filter(switcher.unavailable.contains)
            .compactMap { settings.switcher.shortcuts[$0]?.display }
        status.unavailableCaptures = CaptureKind.allCases.filter(capture.shortcuts.unavailable.contains)
            .compactMap { settings.capture.shortcuts[$0]?.display }
        layout.shortcuts.setExcepted(switcher.exceptedApp != nil)
        recorder.recheck()
        menuBar?.update(switcherRunning: switcher.isRunning)
    }

    // MARK: Settings

    private func connectSettings() {
        for scope in SwitcherScope.allCases {
            _ = switcher.setShortcut(settings.switcher.shortcuts[scope], for: scope)
        }
        switcher.onAllowTabs = { [weak self] in self?.browsers.allow($0) }
        switcher.onStatusChange = { [weak self] in self?.showStatus() }
        // Emits the current value immediately, then every change.
        settings.$switcher
            .removeDuplicates()
            .sink { [weak self] in self?.switcher.apply($0) }
            .store(in: &subscriptions)
        recorder.setPaused = { [weak self] paused in
            // The shortcut was taken while it was free. The menu bar and the setup window say so.
            guard let self else { return }
            self.capture.shortcuts.setRecording(paused)
            self.layout.shortcuts.setRecording(paused)
            guard !self.switcher.setRecording(paused) else { return }
            self.accessibilityChanged(self.permissions.accessibilityGranted)
        }
        recorder.shortcuts = { [weak self] in
            guard let self else { return [:] }
            var used: [ShortcutPurpose: KeyCombo] = [:]
            for (scope, shortcut) in self.settings.switcher.shortcuts { used[ShortcutPurpose(scope)] = shortcut }
            for (kind, shortcut) in self.settings.capture.shortcuts { used[ShortcutPurpose(kind)] = shortcut }
            if let modifiers = self.settings.layout.modifiers { used[.layout] = LayoutSettings.combo(for: modifiers) }
            return used
        }
        recorder.isUnavailable = { [weak self] purpose in
            guard let self else { return false }
            if purpose == .layout { return !self.layout.shortcuts.unavailable.isEmpty }
            return purpose.scope.map(self.switcher.unavailable.contains) ?? purpose.capture.map(self.capture.shortcuts.unavailable.contains) ?? false
        }
        recorder.offReason = { [weak self] in
            guard let self, !self.switcher.isRunning else { return nil }
            return self.permissions.accessibilityGranted
                ? "\(self.settings.switcher.shortcut.display) is not available. Choose another shortcut for all windows."
                : "Accessibility is not allowed."
        }
        recorder.needsPermission = { [weak self] in self.map { !$0.permissions.accessibilityGranted } ?? false }
        recorder.use = { [weak self] shortcut, purpose in
            guard let self else { return false }
            if purpose == .layout {
                self.settings.layout.modifiers = shortcut?.modifiers
                return true
            }
            if let scope = purpose.scope { return self.useShortcut(shortcut, for: scope) }
            return purpose.capture.map { self.useShortcut(shortcut, forCapturing: $0) } ?? false
        }
    }

    private func connectLayout() {
        layout.windows = LayoutFeature.Windows(
            focused: { [weak self] in self?.switcher.focusedWindow },
            element: { [weak self] in self?.switcher.element(for: $0) },
            rescan: { [weak self] in self?.switcher.rescan($0) },
            switcher: { [weak self] key in self?.switcher.arrangeSelected(key.arrow, otherScreen: key.otherScreen) ?? false }
        )
        switcher.arranger = layout
        switcher.onWindowsChanged = { [weak self] in self?.layout.windowsChanged(alive: $0) }
        recorder.layoutUnavailable = { [weak self] in self?.layout.shortcuts.unavailable ?? [] }
        // Emits the current value immediately, then every change.
        settings.$layout
            .removeDuplicates()
            .sink { [weak self] in
                guard let self else { return }
                self.switcher.layoutModifiers = $0.modifiers
                self.layout.shortcuts.set($0.modifiers)
                self.layout.setDropZones(allowed: self.switcher.isRunning, on: $0.dropZones)
                self.showStatus()
            }
            .store(in: &subscriptions)
    }

    private func startCapturing() {
        capture.isAllowed = { [weak self] in self?.permissions.screenRecording == .allowed }
        capture.onNotAllowed = { [weak self] in self?.showOnboarding() }
        capture.onAreaCaptured = { [weak self] in self?.settings.capture.previousArea = $0 }
        switcher.onOpen = { [weak self] in self?.capture.interrupt() }
        capture.start(settings.capture)
        settings.$capture
            .removeDuplicates()
            .sink { [weak self] in self?.capture.apply($0) }
            .store(in: &subscriptions)
        showStatus()
    }

    private func useShortcut(_ shortcut: KeyCombo?, forCapturing kind: CaptureKind) -> Bool {
        defer { showStatus() }
        guard capture.shortcuts.set(shortcut, for: kind) else { return false }
        settings.capture.setShortcut(shortcut, for: kind)
        return true
    }

    private func useShortcut(_ shortcut: KeyCombo?, for scope: SwitcherScope) -> Bool {
        let previous = settings.switcher.shortcuts[scope]
        guard switcher.setShortcut(shortcut, for: scope) else {
            showStatus()
            return false
        }
        settings.switcher.setShortcut(shortcut, for: scope)
        showStatus()
        // Off although it is allowed to run: the old shortcut did not work. Try with the new one.
        if !switcher.isRunning, permissions.accessibilityGranted {
            accessibilityChanged(true)
            // With another shortcut changed, the one for all windows is still the problem.
            if !switcher.isRunning, scope == .allWindows {
                _ = switcher.setShortcut(previous, for: scope)
                settings.switcher.setShortcut(previous, for: scope)
                return false
            }
        }
        return true
    }

    @objc private func openSettings() { showSettings() }

    private func showSettings(_ category: SettingsCategory? = nil) {
        if settingsWindow == nil {
            settingsWindow = SettingsWindowController(store: settings, recorder: recorder, browsers: browsers, permissions: permissions, windows: windows) { [weak self] in self?.showOnboarding() }
        }
        // A shortcut that may not work is why the user is here, or should be.
        switcher.recheckShortcuts()
        // Someone who has the window open already stays on their page.
        let isOpen = settingsWindow.map { windows.contains($0.window) } ?? false
        settingsWindow?.show(hasConflict && !isOpen ? .shortcuts : category)
    }

    private func showOnboarding() {
        if onboarding == nil {
            onboarding = OnboardingWindowController(
                permissions: permissions, status: status, settings: settings, windows: windows,
                retry: { [weak self] in
                    guard let self else { return }
                    self.accessibilityChanged(self.permissions.accessibilityGranted)
                },
                changeShortcut: { [weak self] in self?.showSettings(.shortcuts) }
            )
        }
        onboarding?.show()
    }

    @objc private func showAbout() {
        let before = NSApp.windows
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "AraUtils",
            .credits: NSAttributedString(
                string: "Small, fast utilities for macOS.",
                attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor]
            ),
        ])
        // AppKit makes one panel and keeps it.
        aboutPanel = aboutPanel ?? NSApp.windows.first { !before.contains($0) }
        aboutPanel.map { windows.show($0, as: "About AraUtils") }
    }

    private func anotherInstanceIsRunning() -> Bool {
        guard let bundleID = Bundle.main.bundleIdentifier else { return false }
        let own = ProcessInfo.processInfo.processIdentifier
        return NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .contains { $0.processIdentifier != own }
    }
}
