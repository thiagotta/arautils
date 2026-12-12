import AppKit
import AraCore
import AraPlatform
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let permissions = Permissions()
    private let switcher = SwitcherFeature()
    private let status = SetupStatus()
    private let settings = SettingsStore(defaults: .standard)
    private let recorder = ShortcutRecorder()
    private var settingsWindow: SettingsWindowController?
    private var menuBar: MenuBarController?
    private var onboarding: OnboardingWindowController?
    private var subscriptions: Set<AnyCancellable> = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        if anotherInstanceIsRunning() {
            Log.app.notice("Another copy of AraUtils is already running; quitting this one")
            NSApp.terminate(nil)
            return
        }

        NSApp.mainMenu = MainMenu.make(target: self, settings: #selector(openSettings))
        menuBar = MenuBarController(
            permissions: permissions, status: status, settings: settings,
            showSettings: { [weak self] in self?.showSettings() },
            showPermissions: { [weak self] in self?.showOnboarding() }
        )
        connectSettings()
        permissions.startMonitoring()
        // Emits the current value immediately, then every change.
        permissions.$accessibilityGranted
            .removeDuplicates()
            .sink { [weak self] granted in self?.accessibilityChanged(granted) }
            .store(in: &subscriptions)

        if !switcher.isRunning || CommandLine.arguments.contains(LaunchIdentity.showSetupFlag) {
            showOnboarding()
        } else if recorder.conflict(of: settings.switcher.shortcut) != nil || (!settings.showsMenuBarIcon && !openedAtLogin()) {
            // Either the shortcut may no longer work, or nothing else would show that AraUtils opened.
            showSettings()
        }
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
        switcher.stop()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// The app was opened while already running. It has no Dock icon or main window, so without an
    /// answer here it would look as if nothing happened.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        permissions.refresh()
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
        showStatus()
    }

    private func showStatus() {
        status.isSwitcherRunning = switcher.isRunning
        menuBar?.update(switcherRunning: switcher.isRunning)
    }

    // MARK: Settings

    private func connectSettings() {
        _ = switcher.setShortcut(settings.switcher.shortcut)
        // Emits the current value immediately, then every change.
        settings.$switcher
            .removeDuplicates()
            .sink { [weak self] in self?.switcher.apply($0) }
            .store(in: &subscriptions)
        recorder.setPaused = { [weak self] paused in
            guard let self, !self.switcher.setShortcutPaused(paused) else { return }
            // The shortcut was taken while it was free. Stopping makes the menu bar and the setup
            // window say so.
            self.switcher.stop()
            self.accessibilityChanged(self.permissions.accessibilityGranted)
        }
        recorder.use = { [weak self] shortcut in self?.useShortcut(shortcut) ?? false }
    }

    private func useShortcut(_ shortcut: KeyCombo) -> Bool {
        let previous = settings.switcher.shortcut
        guard switcher.setShortcut(shortcut) else {
            showStatus()
            return false
        }
        settings.switcher.shortcut = shortcut
        // Off although it is allowed to run: the old shortcut did not work. Try with the new one.
        if !switcher.isRunning, permissions.accessibilityGranted {
            accessibilityChanged(true)
            if !switcher.isRunning {
                _ = switcher.setShortcut(previous)
                settings.switcher.shortcut = previous
                return false
            }
        }
        return true
    }

    @objc private func openSettings() { showSettings() }

    private func showSettings(_ category: SettingsCategory? = nil) {
        if settingsWindow == nil {
            settingsWindow = SettingsWindowController(store: settings, recorder: recorder) { [weak self] in self?.showOnboarding() }
        }
        // A shortcut that may not work is why the user is here, or should be.
        let needsAttention = recorder.conflict(of: settings.switcher.shortcut) != nil
        settingsWindow?.show(needsAttention ? .switcher : category)
    }

    private func showOnboarding() {
        if onboarding == nil {
            onboarding = OnboardingWindowController(
                permissions: permissions, status: status, settings: settings,
                retry: { [weak self] in
                    guard let self else { return }
                    self.accessibilityChanged(self.permissions.accessibilityGranted)
                },
                changeShortcut: { [weak self] in self?.showSettings(.switcher) }
            )
        }
        onboarding?.show()
    }

    private func anotherInstanceIsRunning() -> Bool {
        guard let bundleID = Bundle.main.bundleIdentifier else { return false }
        let own = ProcessInfo.processInfo.processIdentifier
        return NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .contains { $0.processIdentifier != own }
    }
}
