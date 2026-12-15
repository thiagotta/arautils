import AppKit
import AraCore
import AraPlatform
import SwitcherCore
import SwitcherUI

extension LiveCheck {
    /// Only dragging through the switcher; moves the pointer.
    static let dragOnly = "drag"

    /// Drags a file of the test app over the real panel, the way a person would, and cancels the
    /// drag as the switcher's Escape does. Moves the pointer for a few seconds and puts it back.
    /// Clicks only on the test app's own window, and the button always goes up there, where nothing
    /// takes a drop. Escape goes to the test app alone.
    static func checkDragging() async {
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: testApp).first else {
            return report(false, "The test app is running")
        }
        let pid = app.processIdentifier
        func pause(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }
        var heard: [String] = []
        let center = DistributedNotificationCenter.default()
        let tokens = ["dragBegan", "dragEnded"].map { name in
            center.addObserver(forName: .init(testApp + "." + name), object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { heard.append(name) }
            }
        }
        defer { tokens.forEach(center.removeObserver) }
        func wait(for name: String) async -> Bool {
            for _ in 0..<40 where !heard.contains(name) { await pause(0.05) }
            return heard.contains(name)
        }

        /// Windows on screen, front to back, in global coordinates with the origin top left.
        func windows() -> [[String: Any]] {
            CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        }
        func bounds(_ info: [String: Any]) -> CGRect? {
            (info[kCGWindowBounds as String] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) }
        }
        /// The process whose window is topmost at a point.
        func owner(at point: CGPoint) -> pid_t? {
            windows().first { info in
                // The Dock lays a window over each whole screen that clicks go through.
                let isDockOverlay = info[kCGWindowOwnerName as String] as? String == "Dock"
                    && NSScreen.screens.contains { bounds(info)?.size == $0.frame.size }
                return !isDockOverlay && bounds(info)?.contains(point) == true && (info[kCGWindowAlpha as String] as? Double ?? 1) > 0
            }?[kCGWindowOwnerPID as String] as? pid_t
        }
        func isOnScreen(_ number: Int) -> Bool { windows().contains { $0[kCGWindowNumber as String] as? Int == number } }
        let height = NSScreen.screens.first?.frame.height ?? 0
        func global(_ point: NSPoint) -> CGPoint { CGPoint(x: point.x, y: height - point.y) }
        let events = CGEventSource(stateID: .hidSystemState)
        func post(_ type: CGEventType, at point: CGPoint) {
            CGEvent(mouseEventSource: events, mouseType: type, mouseCursorPosition: point, mouseButton: .left)?.post(tap: .cghidEventTap)
        }
        func drag(from start: CGPoint, to end: CGPoint, steps: Int = 15) async {
            for step in 1...steps {
                let t = CGFloat(step) / CGFloat(steps)
                post(.leftMouseDragged, at: CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t))
                await pause(0.02)
            }
        }

        DistributedNotificationCenter.default().postNotificationName(.init(testApp + ".dragWindow"), object: nil, userInfo: nil, deliverImmediately: true)
        await pause(0.5)
        guard let source = windows().first(where: { $0[kCGWindowOwnerPID as String] as? pid_t == pid && bounds($0)?.width == 240 }),
              let frame = bounds(source) else { return report(false, "The test app shows a window to drag from") }
        let start = CGPoint(x: frame.midX, y: frame.maxY - 40)
        guard owner(at: start) == pid else {
            for info in windows().filter({ bounds($0)?.contains(start) == true }).prefix(4) {
                print("  – at \(start): \(info[kCGWindowOwnerName as String] ?? "?") layer \(info[kCGWindowLayer as String] ?? "?") alpha \(info[kCGWindowAlpha as String] ?? "?") \(bounds(info) ?? .zero)")
            }
            return report(false, "Nothing covers the test app's window")
        }
        let pointer = CGEvent(source: nil)?.location ?? start
        defer { CGWarpMouseCursorPosition(pointer) }
        var reported: [Modifiers] = []
        let watcher = ModifierWatcher { reported.append($0) }
        watcher.start()
        defer { watcher.stop() }
        await pause(0.1)
        // ⌥ once, as for the switcher.
        for isDown in [true, false] {
            let event = CGEvent(keyboardEventSource: events, virtualKey: 58, keyDown: isDown)
            event?.flags = isDown ? .maskAlternate : []
            event?.post(tap: .cghidEventTap)
            await pause(0.05)
        }
        await pause(0.1)
        report(reported.suffix(2) == [.option, []], "The listener sees ⌥ go down and up")

        post(.leftMouseDown, at: start)
        defer { post(.leftMouseUp, at: start) }
        await pause(0.1)
        var position = CGPoint(x: start.x + 40, y: start.y + 10)
        await drag(from: start, to: position, steps: 5)
        report(await wait(for: "dragBegan"), "A drag starts in the test app")
        report(watcher.clickedApp == pid, "AraUtils knows which app the drag comes from")

        if CommandLine.arguments.contains("real") {
            return await throughTheRunningCopy(events: events, from: position, testApp: pid, heard: { heard }, post: post)
        }

        let panel = SwitcherPanelController(icon: SwitcherFixtures.icon)
        var pointed: [Int] = []
        panel.onPointerMoved = { pointed.append($0) }
        panel.present(items: SwitcherFixtures.windows(5), selection: 1, thumbnails: nil)
        defer { panel.dismiss() }
        await pause(0.2)
        guard let tile = panel.screenPoint(ofTile: 3).map(global) else { return report(false, "The panel shows tiles") }
        await drag(from: position, to: tile)
        position = tile
        await pause(0.2)
        report(pointed.last == 3, "Pointing at a tile while dragging selects it")
        // The middle of a tile without a picture is its placeholder icon, an image view.
        let before = pointed.count
        await drag(from: position, to: CGPoint(x: tile.x + 4, y: tile.y + 3), steps: 3)
        await pause(0.2)
        report(pointed.count > before, "The panel still follows the drag over a tile's icon")

        guard DragCancellation.isButtonDown, let source = watcher.clickedApp, source == pid else {
            return report(false, "Escape goes to the app the drag comes from")
        }
        DragCancellation.sendEscape(to: source)
        panel.dismiss()
        report(await wait(for: "dragEnded"), "The switcher's Escape also cancels the drag, although that app is not in front")
        await pause(0.2)
        report(!isOnScreen(panel.windowNumber), "The switcher goes away during a drag")
    }

    /// The same with the copy of AraUtils that is running, through its own shortcut ⌥⇥. Escape is
    /// pressed only once its switcher is on screen, so that nothing else gets it.
    private static func throughTheRunningCopy(
        events: CGEventSource?, from position: CGPoint, testApp testPID: pid_t, heard: () -> [String], post: (CGEventType, CGPoint) -> Void
    ) async {
        let own = ProcessInfo.processInfo.processIdentifier
        guard let running = NSRunningApplication.runningApplications(withBundleIdentifier: "app.arautils.AraUtils")
            .first(where: { $0.processIdentifier != own })?.processIdentifier else { return report(false, "AraUtils is running") }
        func key(_ code: CGKeyCode, _ isDown: Bool, _ flags: CGEventFlags) {
            let event = CGEvent(keyboardEventSource: events, virtualKey: code, keyDown: isDown)
            event?.flags = flags
            event?.post(tap: .cghidEventTap)
        }
        func panelInfo() -> [[String: Any]] {
            let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
            return list.filter {
                $0[kCGWindowOwnerPID as String] as? pid_t == running
                    && $0[kCGWindowLayer as String] as? Int == Int(CGWindowLevelForKey(.popUpMenuWindow))
                    && ($0[kCGWindowAlpha as String] as? Double ?? 0) > 0
            }
        }
        func panels() -> [Int] { panelInfo().compactMap { $0[kCGWindowNumber as String] as? Int } }
        func pause(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }
        key(58, true, .maskAlternate)
        defer { key(58, false, []) }
        await pause(0.05)
        key(48, true, .maskAlternate)
        key(48, false, .maskAlternate)
        await pause(0.5)
        let shown = panels()
        report(!shown.isEmpty, "The running AraUtils shows its switcher during the drag")
        guard !shown.isEmpty else { return }
        if let bounds = (panelInfo().first?[kCGWindowBounds as String] as? NSDictionary).flatMap({ CGRect(dictionaryRepresentation: $0) }) {
            // Over the switcher, where the drag points at tiles, to the second row if there is one.
            let target = CGPoint(x: bounds.midX - bounds.width / 5, y: bounds.minY + bounds.height * 0.6)
            for step in 1...15 {
                let t = CGFloat(step) / 15
                post(.leftMouseDragged, CGPoint(x: position.x + (target.x - position.x) * t, y: position.y + (target.y - position.y) * t))
                await pause(0.03)
            }
            await pause(0.4)
        }
        if CommandLine.arguments.contains("handover") {
            return await handOver(key, panels: panels, heard: heard, testApp: testPID)
        }
        key(53, true, .maskAlternate)
        key(53, false, .maskAlternate)
        for wait in [0.1, 0.3, 0.6, 1.2] {
            await pause(wait)
            print("  – after Escape: switcher windows on screen \(panels()), drag ended \(heard().contains("dragEnded"))")
        }
        report(panels().isEmpty, "Its switcher goes away after Escape")
        report(heard().contains("dragEnded"), "The drag is cancelled")
    }

    /// Lets go of ⌥ over the running copy's switcher, so that another window comes forward while
    /// the drag goes on, and cancels the drag with a plain Escape there.
    private static func handOver(_ key: (CGKeyCode, Bool, CGEventFlags) -> Void, panels: () -> [Int], heard: () -> [String], testApp pid: pid_t) async {
        func pause(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }
        key(58, false, [])
        await pause(0.5)
        report(panels().isEmpty && !heard().contains("dragEnded"), "Letting go of ⌥ switches, and the drag goes on")
        // Only if the running copy says it holds Escape now: then nobody else gets it.
        let log = Process()
        log.executableURL = URL(fileURLWithPath: "/usr/bin/log")
        log.arguments = ["show", "--last", "5s", "--style", "compact", "--predicate", "subsystem == \"app.arautils\" AND process == \"AraUtils\""]
        let output = Pipe()
        log.standardOutput = output
        try? log.run()
        log.waitUntilExit()
        let lines = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            .split(separator: "\n").filter { $0.contains("Escape is") || $0.contains("Session keys gone") }
        lines.forEach { print("  – log: " + ($0.components(separatedBy: "] ").last ?? "")) }
        let isKept = lines.last?.contains("Escape is kept") == true
        report(isKept, "AraUtils keeps Escape for the drag")
        guard isKept else { return }
        key(53, true, [])
        key(53, false, [])
        for _ in 0..<30 where !heard().contains("dragEnded") { await pause(0.05) }
        report(heard().contains("dragEnded"), "Escape in the other app cancels the drag")
        await pause(0.3)
        report(NSWorkspace.shared.frontmostApplication?.processIdentifier == pid, "The app the drag came from is in front again")
    }
}
