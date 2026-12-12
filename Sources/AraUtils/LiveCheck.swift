import AppKit
import AraCore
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
            step = name
            let start = ProcessInfo.processInfo.systemUptime
            let accepted = await act(action, on: title)
            let reached = await wait(condition) != nil
            report(accepted && reached, name, ProcessInfo.processInfo.systemUptime - start)
        }

        let found = await wait { ["Plain", "Second", "Unsaved", "Fixed"].allSatisfy { window($0) != nil } }
        report(found != nil, "Lists the test app's four windows", found)
        guard found != nil else { return }
        // Somebody may be using the Mac meanwhile and change apps, or click a test window. Only the
        // test app coming to the front by itself is our doing.
        var step = "listing", arrivals: [(pid: pid_t, step: String, sinceInput: Double)] = []
        let token = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            let pid = app?.processIdentifier ?? 0
            // Only how long ago, to tell a click on a test window from something we did.
            let sinceInput = [CGEventType.leftMouseDown, .leftMouseUp, .keyDown, .flagsChanged]
                .map { CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: $0) }.min() ?? .infinity
            MainActor.assumeIsolated { arrivals.append((pid, step, sinceInput)) }
        }
        defer { NSWorkspace.shared.notificationCenter.removeObserver(token) }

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
        let stolen = arrivals.filter { $0.pid == pid && $0.sinceInput > 0.3 }
        report(stolen.isEmpty, "The test app never came to the front by itself")
        for arrival in arrivals {
            print("  – \(arrival.pid == pid ? "The test app" : "Another app") came to the front during: \(arrival.step); last click or key \(Int(arrival.sinceInput * 1000)) ms before")
        }

        await expect("Quits the app", .quitApp, on: "Plain") { app.isTerminated && window("Plain") == nil }
        source.stop()
        checkGuard()
    }

    /// Starts the real guard. It is told about shortcuts that are on, so that switching them on
    /// when this process ends changes nothing. The script then checks that it is gone.
    private static let guardian = GuardProcess(executable: GuardProcess.bundled)
    private static func checkGuard() {
        let ids = GuardProtocol.shortcuts.map(\.forward).filter { SystemShortcuts.isEnabled(id: $0) }
        guard !ids.isEmpty else { return print("  – The guard is in use by the running AraUtils; not checked") }
        let start = ProcessInfo.processInfo.systemUptime
        let listens = guardian.tell(ids)
        report(listens, "Starts the guard for shortcuts of macOS", ProcessInfo.processInfo.systemUptime - start)
        if let pid = guardian.processIdentifier { print("guard \(pid)") }
    }
}
