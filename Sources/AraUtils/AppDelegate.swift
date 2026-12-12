import AppKit
import AraCore
import AraPlatform
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let permissions = Permissions()
    private let switcher = SwitcherFeature()
    private let status = SetupStatus()
    private var menuBar: MenuBarController?
    private var onboarding: OnboardingWindowController?
    private var subscriptions: Set<AnyCancellable> = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        if anotherInstanceIsRunning() {
            Log.app.notice("Another copy of AraUtils is already running; quitting this one")
            NSApp.terminate(nil)
            return
        }

        menuBar = MenuBarController(permissions: permissions, status: status) { [weak self] in self?.showOnboarding() }
        permissions.startMonitoring()
        // Emits the current value immediately, then every change.
        permissions.$accessibilityGranted
            .removeDuplicates()
            .sink { [weak self] granted in self?.accessibilityChanged(granted) }
            .store(in: &subscriptions)

        if !switcher.isRunning || CommandLine.arguments.contains(LaunchIdentity.showSetupFlag) { showOnboarding() }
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
        showOnboarding()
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
        status.isSwitcherRunning = switcher.isRunning
        menuBar?.update(switcherRunning: switcher.isRunning)
    }

    private func showOnboarding() {
        if onboarding == nil {
            onboarding = OnboardingWindowController(permissions: permissions, status: status) { [weak self] in
                guard let self else { return }
                self.accessibilityChanged(self.permissions.accessibilityGranted)
            }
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
