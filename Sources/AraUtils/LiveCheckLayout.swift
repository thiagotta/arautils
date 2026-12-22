import AppKit
import AraCore
import LayoutCore
import LayoutPlatform
import SwitcherCore
import SwitcherPlatform

extension LiveCheck {
    /// Only arranging windows with the layout keys' code, on the test app's windows and one window
    /// of its own.
    static let layoutOnly = "layout"

    /// Drives the real `LayoutFeature` (planner, memory and mover) on the test app's windows and
    /// compares where they end with what the planner says. Presses no keys: the keys themselves
    /// are checked by hand.
    static func checkLayout() async {
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: testApp).first else {
            return report(false, "The test app is running")
        }
        let pid = app.processIdentifier
        let source = AXWindowSource()
        source.start()
        let feature = LayoutFeature()
        feature.windows = LayoutFeature.Windows(element: { source.element(for: $0) }, rescan: { source.rescan($0) })
        let screens = LayoutScreens.current()
        print("  – \(screens.count) screen(s)")

        func window(_ title: String) -> WindowSnapshot? { source.orderedWindows.first { $0.pid == pid && $0.title == title } }
        func frame(_ window: WindowSnapshot) -> CGRect? { LayoutScreens.frames(of: [window.id.raw])[window.id.raw] }
        func wait(_ condition: () -> Bool) async -> Bool {
            let start = ProcessInfo.processInfo.systemUptime
            while ProcessInfo.processInfo.systemUptime - start < 3 {
                if condition() { return true }
                try? await Task.sleep(for: .milliseconds(10))
            }
            return false
        }
        /// Presses one layout key for the window and waits for the answer. Returns the time it took.
        func press(_ arrow: Arrow, _ otherScreen: Bool = false, on target: WindowSnapshot) async -> (Bool, Double) {
            // The safeguard: only ever a window of the test app or of this check.
            guard target.pid == pid || target.pid == ProcessInfo.processInfo.processIdentifier else { return (false, 0) }
            let start = ProcessInfo.processInfo.systemUptime
            let accepted = await withCheckedContinuation { done in
                feature.arrange(arrow, otherScreen: otherScreen, window: target) { done.resume(returning: $0) }
            }
            return (accepted, ProcessInfo.processInfo.systemUptime - start)
        }
        func expect(_ name: String, _ arrow: Arrow, on title: String, at expected: @escaping (CGRect) -> CGRect?) async {
            guard let target = window(title), let before = frame(target) else { return report(false, "\(name): window found") }
            let (accepted, seconds) = await press(arrow, on: target)
            guard let wanted = expected(before) else { return report(false, "\(name): expected frame") }
            let reached = await wait { frame(target).map { LayoutGeometry.matches($0, wanted) } ?? false }
            report(accepted && reached, name, seconds)
            if !reached { print("  – at \(frame(target).map { "\($0)" } ?? "?"), wanted \(wanted)") }
        }
        func screen(of frame: CGRect) -> LayoutScreen? { LayoutGeometry.screen(of: frame, among: screens) }
        func placement(_ placement: Placement) -> (CGRect) -> CGRect? {
            { before in screen(of: before).flatMap { placement.frame(in: $0.usable) } }
        }

        guard await wait({ ["Plain", "Second", "Fixed"].allSatisfy { window($0) != nil } }) else {
            return report(false, "Lists the test app's windows")
        }
        guard let plain = window("Plain"), let original = frame(plain), let home = screen(of: original) else {
            return report(false, "The test window is on a screen")
        }

        await expect("← puts it on the left half", .left, on: "Plain", at: placement(.half(.left)))
        await expect("↑ makes the top-left quarter", .up, on: "Plain", at: placement(.quarter(.top, .left)))
        await expect("↑ again fills the screen", .up, on: "Plain", at: placement(.fill))
        await expect("↓ goes back to before", .down, on: "Plain") { _ in original }
        await expect("→ puts it on the right half", .right, on: "Plain", at: placement(.half(.right)))
        await expect("↓ makes the bottom-right quarter", .down, on: "Plain", at: placement(.quarter(.bottom, .right)))
        await expect("← makes the bottom-left quarter", .left, on: "Plain", at: placement(.quarter(.bottom, .left)))
        await expect("↑ makes it the left half", .up, on: "Plain", at: placement(.half(.left)))
        await expect("→ goes back to before", .right, on: "Plain") { _ in original }

        // Quick presses, without waiting for answers: where the planner says three steps lead.
        do {
            var memory = LayoutMemory()
            var situation = memory.situation(of: 1, frame: original, screens: screens)!
            var last: LayoutOutcome = .nothing
            for _ in 0..<3 {
                last = LayoutPlanner.step(LayoutKey(.left), from: situation, screens: screens)
                _ = memory.willArrange(1, from: situation, to: last)
                situation = memory.situation(of: 1, frame: original, screens: screens)!
            }
            let start = ProcessInfo.processInfo.systemUptime
            var answers = 0
            for _ in 0..<3 { feature.arrange(.left, otherScreen: false, window: plain) { _ in answers += 1 } }
            let done = await wait { answers == 3 }
            if case .arrange(let wanted, _, _) = last {
                let reached = await wait { frame(plain).map { LayoutGeometry.matches($0, wanted) } ?? false }
                report(done && reached, "Three quick ← end where the planner says", ProcessInfo.processInfo.systemUptime - start)
                if !reached { print("  – at \(frame(plain).map { "\($0)" } ?? "?"), wanted \(wanted)") }
            } else {
                report(false, "Three quick ← lead somewhere")
            }
        }

        // A window of a fixed size moves only, against the outer edge.
        if let fixed = window("Fixed"), let size = frame(fixed)?.size {
            await expect("A fixed-size window goes against the left edge, same size", .left, on: "Fixed") { before in
                screen(of: before).flatMap { screen in
                    Placement.half(.left).frame(in: screen.usable).map {
                        LayoutGeometry.align(size: size, target: $0, placement: .half(.left), usable: screen.usable)
                    }
                }
            }
        }

        // ⇧ with nowhere to go, or to the next screen when there is one.
        if let second = window("Second") {
            let neighbour = screen(of: frame(second) ?? .zero).flatMap { LayoutPlanner.neighbour(of: $0, toward: .right, among: screens) }
            let (accepted, seconds) = await press(.right, true, on: second)
            if let neighbour {
                let reached = await wait { frame(second).map { screen(of: $0) == neighbour } ?? false }
                report(accepted && reached, "⌃⌥⇧→ moves it to the screen on the right", seconds)
            } else {
                report(!accepted, "⌃⌥⇧→ with no screen on the right is refused", seconds)
            }
            // ↓ on a free window minimises it; then it comes back for the next run.
            _ = await press(.left, on: second)
            _ = await press(.right, on: second)
            let (minimized, _) = await press(.down, on: second)
            source.rescan(pid)
            let isMinimized = await wait { window("Second")?.isMinimized == true }
            report(minimized && isMinimized, "↓ on a free window minimises it")
            if isMinimized, let element = source.element(for: second.id) {
                AXUIElementSetAttributeValue(element, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
            }
        }

        // One of AraUtils' own windows: moved without Accessibility, and it cannot be resized.
        let own = NSWindow(contentRect: NSRect(x: home.frame.minX + 200, y: 200, width: 300, height: 160), styleMask: [.titled], backing: .buffered, defer: false)
        own.title = "Layout check"
        own.isReleasedWhenClosed = false
        own.orderFrontRegardless()
        let snapshot = WindowSnapshot(id: WindowID(UInt32(own.windowNumber)), pid: ProcessInfo.processInfo.processIdentifier, appName: "AraUtils", title: own.title)
        let (accepted, seconds) = await press(.right, on: snapshot)
        let placed = LayoutScreens.layoutFrame(own.frame)
        let usable = screen(of: placed)?.usable ?? .zero
        report(accepted && abs(placed.maxX - usable.maxX) < 1 && placed.size == CGSize(width: 300, height: own.frame.height),
               "An own window goes against the right edge, same size", seconds)
        own.close()

        await checkDropZones(feature, home: home)
        source.stop()
    }

    /// Drags a window of its own by its title bar with ⇧ held, as a person would: only ever over
    /// that window, which moves with the pointer.
    private static func checkDropZones(_ feature: LayoutFeature, home: LayoutScreen) async {
        feature.setDropZones(allowed: true, on: true)
        defer { feature.setDropZones(allowed: false, on: false) }
        guard feature.isFollowingDrags else { return report(false, "The drag tap starts") }
        let start = CGRect(x: home.usable.midX - 250, y: home.usable.midY - 150, width: 500, height: 300)
        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.title = "Drop zone check"
        window.isReleasedWhenClosed = false
        // Above everything, so that every press lands on it.
        window.level = .floating
        window.setFrame(LayoutScreens.appKitFrame(start), display: true)
        window.orderFrontRegardless()
        defer { window.close() }
        let pointer = CGEvent(source: nil)?.location ?? .zero
        defer { CGWarpMouseCursorPosition(pointer) }
        let events = CGEventSource(stateID: .privateState)
        func post(_ type: CGEventType, at point: CGPoint, shift: Bool) {
            let event = CGEvent(mouseEventSource: events, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
            event?.flags = shift ? .maskShift : []
            event?.post(tap: .cghidEventTap)
        }
        func frame() -> CGRect { LayoutScreens.layoutFrame(window.frame) }
        func wait(_ condition: () -> Bool) async -> Bool {
            let begun = ProcessInfo.processInfo.systemUptime
            while ProcessInfo.processInfo.systemUptime - begun < 2 {
                if condition() { return true }
                try? await Task.sleep(for: .milliseconds(10))
            }
            return false
        }
        /// From the title bar's middle to `to`; returns whether a preview showed just before letting go.
        func drag(to target: CGPoint, shift: Bool) async -> Bool {
            let grip = CGPoint(x: frame().midX, y: frame().minY + 12)
            post(.mouseMoved, at: grip, shift: false)
            try? await Task.sleep(for: .milliseconds(60))
            post(.leftMouseDown, at: grip, shift: false)
            try? await Task.sleep(for: .milliseconds(60))
            for step in 1...30 {
                let t = CGFloat(step) / 30
                post(.leftMouseDragged, at: CGPoint(x: grip.x + (target.x - grip.x) * t, y: grip.y + (target.y - grip.y) * t), shift: shift)
                try? await Task.sleep(for: .milliseconds(12))
            }
            try? await Task.sleep(for: .milliseconds(80))
            let showed = feature.previewFrame != nil
            post(.leftMouseUp, at: target, shift: shift)
            return showed
        }
        func zone(_ placement: Placement) -> CGRect { placement.frame(in: home.usable) ?? .zero }
        _ = feature.takeDragTimes()

        let left = CGPoint(x: home.frame.minX + home.frame.width * 0.08, y: home.frame.midY)
        let showed = await drag(to: left, shift: true)
        let wanted = zone(.half(.left))
        let reached = await wait { LayoutGeometry.matches(frame(), wanted) }
        report(showed && feature.previewFrame == nil, "⇧ while dragging shows the left half's preview, gone after letting go")
        report(reached, "Letting go there puts the window on the left half")
        if !reached { print("  – at \(frame()), wanted \(wanted)") }
        let times = feature.takeDragTimes().sorted()
        let median = times.isEmpty ? 1 : times[times.count / 2]
        print("  – \(times.count) drag events, median \(String(format: "%.2f", median * 1000)) ms, slowest \(String(format: "%.2f", (times.last ?? 0) * 1000)) ms")
        report((times.last ?? 1) <= 0.016, "Each drag event takes AraUtils less than a frame", times.last)

        let accepted = await withCheckedContinuation { done in
            let snapshot = WindowSnapshot(id: WindowID(UInt32(window.windowNumber)), pid: ProcessInfo.processInfo.processIdentifier, appName: "AraUtils", title: window.title)
            feature.arrange(.right, otherScreen: false, window: snapshot) { done.resume(returning: $0) }
        }
        report(accepted && LayoutGeometry.matches(frame(), start), "⌃⌥→ from the left half brings back the frame from before the drag")

        let corner = CGPoint(x: home.frame.maxX - home.frame.width * 0.05, y: home.frame.minY + home.frame.height * 0.08)
        _ = await drag(to: corner, shift: true)
        report(await wait { LayoutGeometry.matches(frame(), zone(.quarter(.top, .right))) }, "The top-right corner gives the top-right quarter")

        let before = frame()
        let right = CGPoint(x: home.frame.maxX - home.frame.width * 0.08, y: home.frame.midY)
        let showedWithout = await drag(to: right, shift: false)
        try? await Task.sleep(for: .milliseconds(200))
        report(!showedWithout && frame().size == before.size && !LayoutGeometry.matches(frame(), zone(.half(.right))), "Without ⇧ no preview, and the window stays where it is dropped")
    }
}
