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
/// Steps 2 and 3 use private symbols; without them it falls back to public API.
/// The event-record technique for step 3 comes from the MIT-licensed yabai window manager.
@MainActor
public final class WindowFocuser: WindowFocusing {
    private let element: @MainActor (WindowID) -> AXUIElement?
    private let queue = DispatchQueue(label: "app.arautils.focus", qos: .userInteractive)

    public init(element: @escaping @MainActor (WindowID) -> AXUIElement?) {
        self.element = element
    }

    public func focus(_ window: WindowSnapshot) {
        let application = NSRunningApplication(processIdentifier: window.pid)
        if window.isAppHidden { application?.unhide() }
        let target = Target(
            pid: window.pid, windowID: window.id.raw, element: element(window.id).map(AXElement.init),
            isMinimized: window.isMinimized
        )
        queue.async { Self.perform(target) }
    }

    private struct Target: Sendable {
        var pid: pid_t
        var windowID: CGWindowID
        var element: AXElement?
        var isMinimized: Bool
    }

    private nonisolated static func perform(_ target: Target) {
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

        if let element = target.element {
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
