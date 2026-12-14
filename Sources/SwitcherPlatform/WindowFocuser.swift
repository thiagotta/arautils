import AppKit
import ApplicationServices
import AraCore
import AraPlatform
import SwitcherCore

/// Brings a chosen window to the front and makes it the key window.
///
/// `NSRunningApplication.activate` cannot target one window and is only advisory on current
/// macOS, so this uses the WindowServer directly:
///   1. restore the window if it is minimised,
///   2. make its process frontmost while raising only that window,
///   3. deliver a synthetic event record that makes the window key,
///   4. ask the app to raise it (the only step that needs the app to answer).
/// For a window on another Space, step 2 also switches Space, after which macOS may focus another
/// window of the app; focus is therefore checked afterwards and corrected.
/// Steps 2 and 3 use private symbols; without them it falls back to public API.
/// The event-record technique for step 3 comes from the MIT-licensed yabai window manager.
@MainActor
public final class WindowFocuser: WindowFocusing {
    private let element: @MainActor (WindowID) -> AXUIElement?
    private let queue = DispatchQueue(label: "app.arautils.focus", qos: .userInteractive)
    /// Seconds after switching to another Space at which focus is checked.
    private static let checks: [TimeInterval] = [0.5, 1.2]
    /// Counts requests, so that a newer one cancels the checks of an older one.
    private var request = 0

    public init(element: @escaping @MainActor (WindowID) -> AXUIElement?) {
        self.element = element
    }

    public func focus(_ window: WindowSnapshot) {
        let application = NSRunningApplication(processIdentifier: window.pid)
        guard !window.isApp else {
            request += 1
            return Self.reopen(application)
        }
        if window.isAppHidden { application?.unhide() }
        let target = Target(
            pid: window.pid, windowID: window.id.raw, element: element(window.id).map(AXElement.init),
            isMinimized: window.isMinimized
        )
        request += 1
        if let own = NSApp.ownWindow(window) {
            // It comes to the Space that is showing, so there is nothing to check afterwards.
            own.makeKeyAndOrderFront(nil)
            queue.async { Self.perform(target) }
            return
        }
        let number = request
        let origin = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let started = ProcessInfo.processInfo.systemUptime
        let listedElsewhere = window.otherSpace != nil
        queue.async {
            // The snapshot can be behind when the user has only just changed Space.
            let isElsewhere = !target.isMinimized && (SpaceService.isElsewhere(WindowID(target.windowID)) ?? listedElsewhere)
            if isElsewhere {
                DispatchQueue.main.async { self.verify(target, number, origin: origin, started: started) }
            }
            Self.perform(target)
        }
    }

    /// What a click on the app's icon in the Dock does: it comes forward and, if it wants to, opens
    /// a window.
    private static func reopen(_ application: NSRunningApplication?) {
        guard let application else { return NSSound.beep() }
        guard let url = application.bundleURL else {
            application.activate()
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.addsToRecentItems = false
        NSWorkspace.shared.openApplication(at: url, configuration: configuration) { _, error in
            guard let error else { return }
            Log.switcher.error("Going to an app without windows failed: \((error as NSError).code)")
            DispatchQueue.main.async { NSSound.beep() }
        }
    }

    private func verify(_ target: Target, _ number: Int, origin: pid_t?, started: TimeInterval) {
        var repair = FocusRepair(target: WindowID(target.windowID), targetPID: target.pid, originPID: origin)
        Task { [weak self] in
            var checks = Self.checks[...]
            while let next = checks.first {
                try? await Task.sleep(for: .milliseconds(50))
                guard let self, self.request == number else { return }
                let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
                guard ProcessInfo.processInfo.systemUptime - started >= next else {
                    repair.noteFrontmost(front)
                    continue
                }
                checks.removeFirst()
                let focused = front == target.pid ? await Self.focusedWindow(of: target.pid) : nil
                guard self.request == number else { return }
                let decision = repair.check(
                    frontmostPID: front, focusedWindow: focused, userClicked: Self.clicked(since: started)
                )
                Log.switcher.info("Focus \(next, format: .fixed(precision: 1)) s after switching Space: \(String(describing: decision), privacy: .public)")
                guard decision == .retry else { return }
                // An app that does not answer would hold up the next switch, so do not ask it.
                let answers = focused != nil || front != target.pid
                self.queue.async { Self.perform(target, askApp: answers) }
            }
        }
    }

    /// Reads from the app off the main thread, and apart from the queue that switches windows.
    private static func focusedWindow(of pid: pid_t) async -> WindowID? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async { continuation.resume(returning: AXScanner.focusedWindow(pid: pid)) }
        }
    }

    /// Whether a physical mouse button went down after the given uptime.
    private static func clicked(since start: TimeInterval) -> Bool {
        let elapsed = ProcessInfo.processInfo.systemUptime - start
        return [CGEventType.leftMouseDown, .rightMouseDown, .otherMouseDown].contains {
            CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: $0) < elapsed
        }
    }

    private struct Target: Sendable {
        var pid: pid_t
        var windowID: CGWindowID
        var element: AXElement?
        var isMinimized: Bool
    }

    private nonisolated static func perform(_ target: Target, askApp: Bool = true) {
        if target.isMinimized, let element = target.element {
            AXUIElementSetAttributeValue(element.ref, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        }

        if let getProcess = PrivateSymbols.getProcessForPID, let setFront = PrivateSymbols.setFrontProcess {
            var psn = ProcessSerialNumber()
            if getProcess(target.pid, &psn) == noErr {
                let result = setFront(&psn, target.windowID, PrivateSymbols.frontProcessUserGenerated)
                if result != .success { Log.switcher.error("Front-process request failed (\(result.rawValue))") }
                makeKeyWindow(&psn, target.windowID)
            }
        } else {
            NSRunningApplication(processIdentifier: target.pid)?.activate()
        }

        if askApp, let element = target.element {
            AXUIElementPerformAction(element.ref, kAXRaiseAction as CFString)
            if PrivateSymbols.postEventRecord == nil {
                AXUIElementSetAttributeValue(element.ref, kAXMainAttribute as CFString, kCFBooleanTrue)
            }
        }
    }

    /// Posts a synthetic pointer press and release addressed to the window, which is what makes
    /// the WindowServer treat it as the key window. The location is far outside any window so
    /// no content is ever hit.
    private nonisolated static func makeKeyWindow(_ psn: inout ProcessSerialNumber, _ windowID: CGWindowID) {
        guard let post = PrivateSymbols.postEventRecord else { return }
        var record = [UInt8](repeating: 0, count: 0x100)
        record[0x04] = 0xF8 // record length
        record[0x3A] = 0x10
        withUnsafeBytes(of: windowID) { record.replaceSubrange(0x3C..<0x40, with: $0) }
        let offscreen = CGPoint(x: 300_000, y: 300_000)
        withUnsafeBytes(of: offscreen) { bytes in
            record.replaceSubrange(0x10..<0x20, with: bytes)
            record.replaceSubrange(0x20..<0x30, with: bytes)
        }
        for phase: UInt8 in [0x01, 0x02] { // press, release
            record[0x08] = phase
            _ = record.withUnsafeMutableBufferPointer { post(&psn, $0.baseAddress!) }
        }
    }
}

extension NSApplication {
    /// The window of this app that a snapshot describes, or nil when it belongs to another app.
    func ownWindow(_ snapshot: WindowSnapshot) -> NSWindow? {
        guard snapshot.pid == ProcessInfo.processInfo.processIdentifier else { return nil }
        return windows.first { $0.windowNumber == Int(snapshot.id.raw) }
    }
}
