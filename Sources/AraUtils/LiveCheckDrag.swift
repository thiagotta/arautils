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
}
