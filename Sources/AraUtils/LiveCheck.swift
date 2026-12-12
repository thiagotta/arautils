import AppKit
import AraPlatform
import SwitcherCore
import SwitcherPlatform

/// Exercises the real window adapters on the windows of the test app, and on nothing else.
/// Started by scripts/live-check.sh.
@MainActor
enum LiveCheck {
    static let flag = "--live-check"
    private static let testApp = "app.arautils.TestWindows"
    private static var failures = 0

    static func run() -> Never {
        NSApplication.shared.setActivationPolicy(.prohibited)
        Task {
            await checks()
            print(failures == 0 ? "All live checks passed" : "\(failures) live checks failed")
            exit(failures == 0 ? 0 : 1)
        }
        NSApplication.shared.run()
        exit(1)
    }

    private static func report(_ passed: Bool, _ name: String, _ seconds: Double? = nil) {
        if !passed { failures += 1 }
        let time = seconds.map { " (\(Int($0 * 1000)) ms)" } ?? ""
        print("  \(passed ? "✓" : "✗") \(name)\(time)")
    }

    private static func checks() async {
        print("AraUtils live check")
        guard AXIsProcessTrusted() else { return report(false, "Accessibility is allowed for AraUtils") }
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: testApp).first else {
            return report(false, "The test app is running")
        }
        let pid = app.processIdentifier
        let source = AXWindowSource()
        source.start()
        let actor = WindowOperator(element: { source.element(for: $0) }, rescan: { source.rescan($0) })

        func window(_ title: String) -> WindowSnapshot? { source.orderedWindows.first { $0.pid == pid && $0.title == title } }
        /// Waits for a condition and returns how long it took, or nil after five seconds.
        func wait(_ condition: () -> Bool) async -> Double? {
            let start = ProcessInfo.processInfo.systemUptime
            while ProcessInfo.processInfo.systemUptime - start < 5 {
                if condition() { return ProcessInfo.processInfo.systemUptime - start }
                try? await Task.sleep(for: .milliseconds(10))
            }
            return nil
        }
        func act(_ action: WindowAction, on title: String) async -> Bool {
            // The safeguard: only ever touches a window of the test app.
            guard let window = window(title), window.pid == pid else { return false }
            return await withCheckedContinuation { done in actor.perform(action, on: window) { done.resume(returning: $0) } }
        }
        func expect(_ name: String, _ action: WindowAction, on title: String, until condition: () -> Bool) async {
            let start = ProcessInfo.processInfo.systemUptime
            let accepted = await act(action, on: title)
            let reached = await wait(condition) != nil
            report(accepted && reached, name, ProcessInfo.processInfo.systemUptime - start)
        }

        let found = await wait { ["Plain", "Second", "Unsaved", "Fixed"].allSatisfy { window($0) != nil } }
        report(found != nil, "Lists the test app's four windows", found)
        guard found != nil else { return }
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier

        await expect("Minimises a window", .minimize, on: "Plain") { window("Plain")?.isMinimized == true }
        await expect("Restores it", .minimize, on: "Plain") { window("Plain")?.isMinimized == false }
        await expect("Hides the app", .hideApp, on: "Plain") { window("Plain")?.isAppHidden == true }
        report(window("Second") != nil && window("Unsaved") != nil, "Its windows stay listed while hidden")
        await expect("Shows the app", .hideApp, on: "Plain") { window("Plain")?.isAppHidden == false }
        await expect("Closes a window", .close, on: "Second") { window("Second") == nil }
        report(window("Plain") != nil, "The others stay")

        let asked = await act(.close, on: "Unsaved")
        try? await Task.sleep(for: .seconds(1.2))
        report(asked && window("Unsaved") != nil, "A window with unsaved changes stays and can ask")
        report(await !act(.close, on: "Fixed"), "Refuses to close a window without a close button")
        report(await !act(.fullscreen, on: "Fixed"), "Refuses full screen where it is not supported")
        let same = NSWorkspace.shared.frontmostApplication?.processIdentifier == front
        report(same, "The app in front is still in front")

        await expect("Quits the app", .quitApp, on: "Plain") { app.isTerminated && window("Plain") == nil }
        source.stop()
    }
}
