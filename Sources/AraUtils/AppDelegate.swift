import AppKit
import AraCore
import AraPlatform
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let permissions = Permissions()
    private let switcher = SwitcherFeature()
    private var menuBar: MenuBarController?
    private var onboarding: OnboardingWindowController?
    private var subscriptions: Set<AnyCancellable> = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        if anotherInstanceIsRunning() {
            Log.app.notice("Another copy of arautils is already running; quitting this one")
            NSApp.terminate(nil)
            return
        }

        menuBar = MenuBarController(permissions: permissions) { [weak self] in self?.showOnboarding() }
        permissions.startMonitoring()
        // Emits the current value immediately, then every change.
        permissions.$accessibilityGranted
            .removeDuplicates()
            .sink { [weak self] granted in self?.accessibilityChanged(granted) }
            .store(in: &subscriptions)

        if !permissions.accessibilityGranted { showOnboarding() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        switcher.stop()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    private func accessibilityChanged(_ granted: Bool) {
        if granted {
            if !switcher.start() {
                Log.app.error("The switcher could not start: its shortcut is unavailable")
            }
        } else {
            switcher.stop()
        }
        menuBar?.update(switcherRunning: switcher.isRunning)
    }

    private func showOnboarding() {
        if onboarding == nil { onboarding = OnboardingWindowController(permissions: permissions) }
        onboarding?.show()
    }

    private func anotherInstanceIsRunning() -> Bool {
        guard let bundleID = Bundle.main.bundleIdentifier else { return false }
        let own = ProcessInfo.processInfo.processIdentifier
        return NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .contains { $0.processIdentifier != own }
    }
}
