import AppKit
import AraCore
import AraPlatform
import SwitcherCore
import SwitcherPlatform
import SwitcherUI
import ScreenCaptureKit

/// Exercises the real window adapters on the windows of the test app, and on nothing else.
/// Started by scripts/live-check.sh.
@MainActor
enum LiveCheck {
    static let flag = "--live-check"
    static let testApp = "app.arautils.TestWindows"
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

    static func report(_ passed: Bool, _ name: String, _ seconds: Double? = nil) {
        if !passed { failures += 1 }
        let time = seconds.map { " (\(Int($0 * 1000)) ms)" } ?? ""
        print("  \(passed ? "✓" : "✗") \(name)\(time)")
    }

    /// Only the part about AraUtils' own windows, which needs no test app.
    static let settingsOnly = "settings"
    /// Only the panel while searching, with made-up windows.
    static let searchOnly = "search"

    private static func checks() async {
        print("AraUtils live check")
        if CommandLine.arguments.contains("capture") { return await checkCapture() }
        guard AXIsProcessTrusted() else { return report(false, "Accessibility is allowed for AraUtils") }
        // Behind the lock screen macOS does not say which windows there are.
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        guard session?["CGSSessionScreenIsLocked"] as? Bool != true else { return report(false, "The screen is unlocked") }
        if CommandLine.arguments.contains(settingsOnly) { return await checkSettingsWindow() }
        if CommandLine.arguments.contains(dragOnly) { return await checkDragging() }
        if CommandLine.arguments.contains(searchOnly) { return await checkSearchPanel() }
        if CommandLine.arguments.contains(layoutOnly) { return await checkLayout() }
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

        func tell(_ name: String) {
            DistributedNotificationCenter.default().postNotificationName(.init(testApp + "." + name), object: nil, userInfo: nil, deliverImmediately: true)
        }
        func tabs() -> [String] { source.orderedWindows.filter { $0.pid == pid && $0.title.hasPrefix("Tab ") }.map(\.title) }
        step = "tabs"
        report(await wait { tabs() == ["Tab 1"] } != nil, "A window with three tabs is one window")
        tell("nextTab")
        let changed = await wait { tabs() == ["Tab 2"] }
        try? await Task.sleep(for: .seconds(0.5))
        report(changed != nil && tabs() == ["Tab 2"], "It still is after changing tabs, with the new title", changed)
        if tabs() != ["Tab 2"] { print("  – listed: \(tabs())") }
        await expect("Minimises it", .minimize, on: "Tab 2") { window("Tab 2")?.isMinimized == true }
        report(tabs() == ["Tab 2"], "It is one window while minimised")
        await expect("Restores it", .minimize, on: "Tab 2") { window("Tab 2")?.isMinimized == false }
        report(tabs() == ["Tab 2"], "And afterwards")
        await expect("Hides its app", .hideApp, on: "Tab 2") { window("Tab 2")?.isAppHidden == true }
        try? await Task.sleep(for: .seconds(0.5))
        report(tabs() == ["Tab 2"], "It is one window while hidden")
        await expect("Shows it again", .hideApp, on: "Tab 2") { window("Tab 2")?.isAppHidden == false }

        step = "badge"
        let badges = DockBadges()
        func readBadge() async -> String?? {
            await withCheckedContinuation { done in
                var isDone = false
                func finish(_ value: String??) {
                    guard !isDone else { return }
                    isDone = true
                    done.resume(returning: value)
                }
                badges.refresh { finish(.some($0[pid])) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { finish(nil) }
            }
        }
        let readingStarted = ProcessInfo.processInfo.systemUptime
        let without = await readBadge()
        report(without == .some(nil), "Reads the Dock, where the test app has no badge", ProcessInfo.processInfo.systemUptime - readingStarted)
        tell("badge")
        try? await Task.sleep(for: .seconds(0.5))
        report(await readBadge() == .some("7"), "Reads the badge it has now")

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

        // Before the test app comes to the front: when it quits there, macOS picks the next app.
        await checkSearchPanel()

        step = "reopening"
        tell("closeAll")
        func withoutWindows() -> WindowSnapshot? { source.appsWithoutWindows.first { $0.pid == pid } }
        let closed = await wait { withoutWindows() != nil }
        report(closed != nil && !source.orderedWindows.contains { $0.pid == pid }, "Without its windows it is listed as an app", closed)
        if let target = withoutWindows() {
            WindowFocuser(element: { source.element(for: $0) }).focus(target)
            let opened = await wait { window("Reopened") != nil && NSWorkspace.shared.frontmostApplication?.processIdentifier == pid }
            report(opened != nil && withoutWindows() == nil, "Choosing it brings it forward with a window", opened)
        }

        await expect("Quits the app", .quitApp, on: "Reopened") { app.isTerminated && window("Reopened") == nil }
        source.stop()
        await checkSettingsWindow()
        checkGuard()
    }

    /// Shows the real panel with made-up windows for a moment, and searches them. Keys are given to
    /// the panel only, never to the system.
    private static func checkSearchPanel() async {
        NSApp.setActivationPolicy(.accessory)
        func front() -> pid_t? { NSWorkspace.shared.frontmostApplication?.processIdentifier }
        func pause(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }
        let panel = SwitcherPanelController(icon: SwitcherFixtures.icon)
        let windows = SwitcherFixtures.windows(5)
        var typed = "", commands: [String] = []
        panel.onSearchText = { typed = $0 }
        panel.onConfirm = { commands.append("confirm") }
        panel.onMoveRows = { commands.append("rows \($0)") }
        panel.onCancel = { commands.append("cancel") }
        let before = front(), menuBar = NSWorkspace.shared.menuBarOwningApplication?.processIdentifier

        panel.present(items: windows, selection: 1, thumbnails: nil)
        await pause(0.1)
        report(!panel.hasKeyboard && NSApp.keyWindow == nil, "The switcher does not take the keyboard")
        let start = ProcessInfo.processInfo.systemUptime
        panel.beginSearch(held: .option, includesTabs: true)
        report(panel.hasKeyboard, "A search does", ProcessInfo.processInfo.systemUptime - start)
        await pause(0.1)
        // Asks macOS: inside this process, AppKit calls the app active whenever a panel has the keyboard.
        let isSame = front() == before && NSWorkspace.shared.menuBarOwningApplication?.processIdentifier == menuBar
        let own = NSRunningApplication.current.isActive
        report(isSame && !own, "The app in front stays the active one")
        if !isSame || own { print("  – before \(before ?? 0), now \(front() ?? 0), AraUtils active: \(own)") }
        // i n, with ⌥ still held; then ↓ and Return. ⌘Q must not quit this process.
        for (key, flags) in [(CGKeyCode(34), CGEventFlags.maskAlternate), (45, .maskAlternate), (12, .maskCommand), (125, []), (36, [])] {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: true) else { continue }
            event.flags = flags
            panel.type(event)
        }
        await pause(0.1)
        report(typed.count == 2 && typed.allSatisfy(\.isASCII), "Letters typed with the modifier still held are plain")
        report(commands == ["rows 1", "confirm"], "↓ and Return reach the results")
        panel.show(WindowSearch.run("in", windows: windows, tabs: SwitcherFixtures.tabs), selection: 0, afterRemoval: false)
        await pause(0.1)
        panel.dismiss()
        await pause(0.3)
        report(!panel.hasKeyboard && NSApp.keyWindow == nil && front() == before, "The keyboard goes back")
        report(!commands.contains("cancel"), "Ending a search does not cancel it a second time")
    }

    /// Shows the real settings window, with default settings that are not saved, and loses and finds it.
    private static func checkSettingsWindow() async {
        NSApp.setActivationPolicy(.accessory)
        func front() -> pid_t? { NSWorkspace.shared.frontmostApplication?.processIdentifier }
        func pause(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }
        func wait(_ condition: () -> Bool) async -> Bool {
            for _ in 0..<40 where !condition() { await pause(0.05) }
            return condition()
        }
        let own = ProcessInfo.processInfo.processIdentifier
        let source = AXWindowSource()
        let windows = AppWindows()
        windows.onChange = {
            source.setOwnWindows(SwitcherFeature.facts(of: windows), focused: windows.focused.map { WindowID(UInt32($0.windowNumber)) })
        }
        source.start()
        defer { source.stop() }
        let focuser = WindowFocuser(element: { source.element(for: $0) })
        let actor = WindowOperator(element: { source.element(for: $0) }, rescan: { source.rescan($0) })
        /// The frontmost ordinary window of all apps.
        func topmost() -> Int? {
            let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
            return list?.first { $0[kCGWindowLayer as String] as? Int == 0 }?[kCGWindowNumber as String] as? Int
        }
        func listed() -> WindowSnapshot? { source.orderedWindows.first { $0.pid == own } }
        let before = NSWorkspace.shared.frontmostApplication
        report(listed() == nil && NSApp.activationPolicy() == .accessory, "Without a window it is not in the Dock")

        let controller = SettingsWindowController(
            store: SettingsStore(defaults: nil), recorder: ShortcutRecorder(), browsers: BrowserAccess(), permissions: Permissions(), windows: windows, showPermissions: {}
        )
        controller.show()
        report(await wait { NSApp.activationPolicy() == .regular && controller.window.isVisible }, "With the settings open it is")
        report(await wait { listed()?.title == "Settings" }, "The switcher lists the settings")
        // macOS does not give the keyboard to a process started in the background, as this one is;
        // the same happens when the window comes back while System Settings is in use.
        report(await wait { topmost() == controller.window.windowNumber }, "They are above the other windows")

        before?.activate()
        _ = await wait { front() != own }
        guard front() != own, let settings = listed() else { return report(false, "Another app comes to the front") }
        report(source.orderedWindows.first?.pid != own, "In another app, its window comes first")
        focuser.focus(settings)
        report(await wait { front() == own && controller.window.isKeyWindow }, "Choosing the settings in the switcher brings them back")

        let size = controller.window.frame
        for look in [NSAppearance.Name.darkAqua, .aqua] {
            controller.window.appearance = NSAppearance(named: look)
            for category in SettingsCategory.allCases {
                controller.select(category)
                await pause(0.25)
                await photograph(controller.window, as: "live-settings-\(category)")
            }
        }
        report(controller.window.frame == size, "Every page leaves the window as it is")

        NSApp.hide(nil)
        _ = await wait { NSApp.isHidden }
        let panel = SwitcherPanelController(icon: SwitcherFixtures.icon)
        panel.present(items: SwitcherFixtures.windows(3), selection: 1, thumbnails: nil)
        await pause(0.2)
        let onScreen = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        report(
            NSApp.isHidden && onScreen.contains { $0[kCGWindowOwnerPID as String] as? Int32 == own && ($0[kCGWindowLayer as String] as? Int ?? 0) > 0 },
            "The switcher appears although AraUtils is hidden"
        )
        panel.dismiss()
        windows.show(controller.window)
        report(await wait { !NSApp.isHidden && topmost() == controller.window.windowNumber }, "Opening the settings again shows them")
        NSApp.hide(nil)
        _ = await wait { NSApp.isHidden }
        if let hidden = listed() {
            report(hidden.isAppHidden, "The settings are listed as hidden")
            focuser.focus(hidden)
            report(await wait { !NSApp.isHidden && front() == own && controller.window.isVisible }, "Choosing them shows them again")
        } else {
            report(false, "The settings are listed while hidden")
        }

        before?.activate()
        _ = await wait { front() != own }
        panel.present(items: SwitcherFixtures.windows(3), selection: 1, thumbnails: nil)
        panel.beginSearch(held: [], includesTabs: false)
        await pause(0.2)
        let searched = panel.hasKeyboard && front() != own
        panel.dismiss()
        await pause(0.3)
        report(searched && front() != own && !controller.window.isKeyWindow, "A search with the settings open gives the keyboard back to the app in front")

        if let settings = listed() { actor.perform(.close, on: settings) { _ in } }
        report(await wait { listed() == nil && !controller.window.isVisible && NSApp.activationPolicy() == .accessory }, "Closed from the switcher, it leaves the Dock")
        report(await wait { front() != own }, "Another app has the keyboard again")
    }

    /// A picture of one of our own windows as it is on screen, for the screen review.
    private static func photograph(_ window: NSWindow, as name: String) async {
        guard CGPreflightScreenCaptureAccess(),
              let content = try? await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true),
              let found = content.windows.first(where: { $0.windowID == CGWindowID(window.windowNumber) })
        else { return print("  – No picture of \(name)") }
        let configuration = SCStreamConfiguration()
        configuration.width = Int(window.frame.width * 2)
        configuration.height = Int(window.frame.height * 2)
        configuration.showsCursor = false
        configuration.ignoreShadowsSingleWindow = true
        guard let image = try? await SCScreenshotManager.captureImage(
            contentFilter: SCContentFilter(desktopIndependentWindow: found), configuration: configuration
        ) else { return print("  – No picture of \(name)") }
        let directory = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/live-check")
        let dark = window.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?
            .write(to: directory.appendingPathComponent("\(name)-\(dark ? "dark" : "light").png"))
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
