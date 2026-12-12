import ApplicationServices
import AraCore
import AraPlatform
import SwitcherCore

/// Accessibility elements are thread-safe CoreFoundation objects; this lets them cross actors.
struct AXElement: @unchecked Sendable {
    let ref: AXUIElement
}

/// What one pass over an app's accessibility tree produced.
struct ScanOutput: @unchecked Sendable {
    /// The app's windows, or nil when the app did not answer.
    var windows: [WindowFacts]?
    var elements: [WindowID: AXElement] = [:]
    /// The window the app reports as focused, if it answered and has one.
    var focused: WindowID?
    /// A newly created observer, when one was requested and could be set up.
    var observer: AXObserver?
}

/// Blocking Accessibility reads. Everything here talks to another process and must run off the
/// main thread.
enum AXScanner {
    static let observedNotifications: [String] = [
        kAXWindowCreatedNotification,
        kAXUIElementDestroyedNotification,
        kAXFocusedWindowChangedNotification,
        kAXMainWindowChangedNotification,
        kAXTitleChangedNotification,
        kAXWindowMiniaturizedNotification,
        kAXWindowDeminiaturizedNotification,
    ]

    private static let windowAttributes: [String] = [
        kAXRoleAttribute, kAXSubroleAttribute, kAXTitleAttribute, kAXMinimizedAttribute, kAXSizeAttribute,
        "AXFullScreen",
    ]

    static func scan(pid: pid_t, installObserver: Bool, callback: AXObserverCallback) -> ScanOutput {
        var output = ScanOutput()
        let app = AXUIElementCreateApplication(pid)

        var value: CFTypeRef?
        switch AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value) {
        case .success:
            var facts: [WindowFacts] = []
            for element in (value as? [AXUIElement]) ?? [] {
                guard let id = windowID(of: element), let window = self.facts(for: element, id: id, pid: pid) else { continue }
                facts.append(window)
                output.elements[id] = AXElement(ref: element)
            }
            output.windows = facts
        case .noValue, .attributeUnsupported:
            output.windows = []
        default:
            // Busy, not ready yet, or refusing: this is "no answer", never "no windows".
            return output
        }

        var focused: CFTypeRef?
        if AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &focused) == .success,
           let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() {
            output.focused = windowID(of: focused as! AXUIElement)
        }

        if installObserver {
            output.observer = makeObserver(pid: pid, app: app, callback: callback)
        }
        return output
    }

    static func windowID(of element: AXUIElement) -> WindowID? {
        guard let getWindow = PrivateSymbols.axGetWindow else { return nil }
        var id: CGWindowID = 0
        guard getWindow(element, &id) == .success, id != 0 else { return nil }
        return WindowID(id)
    }

    private static func facts(for element: AXUIElement, id: WindowID, pid: pid_t) -> WindowFacts? {
        var values: CFArray?
        let options = AXCopyMultipleAttributeOptions(rawValue: 0)
        guard AXUIElementCopyMultipleAttributeValues(element, windowAttributes as CFArray, options, &values) == .success,
              let list = values as? [AnyObject], list.count == 6
        else { return nil }
        guard let role = list[0] as? String else { return nil }
        var size = CGSize.zero
        if CFGetTypeID(list[4]) == AXValueGetTypeID() {
            AXValueGetValue(list[4] as! AXValue, .cgSize, &size)
        }
        return WindowFacts(
            id: id, pid: pid, role: role, subrole: list[1] as? String, title: (list[2] as? String) ?? "",
            size: size, isMinimized: (list[3] as? Bool) ?? false, isFullscreen: (list[5] as? Bool) ?? false
        )
    }

    /// Creates an observer for the app and attaches it to the main run loop. Returns nil when the
    /// app is not ready to be observed yet; the caller retries on a later scan.
    private static func makeObserver(pid: pid_t, app: AXUIElement, callback: AXObserverCallback) -> AXObserver? {
        var created: AXObserver?
        guard AXObserverCreate(pid, callback, &created) == .success, let observer = created else { return nil }
        let context = UnsafeMutableRawPointer(bitPattern: Int(pid))
        for name in observedNotifications {
            let error = AXObserverAddNotification(observer, app, name as CFString, context)
            switch error {
            case .success, .notificationAlreadyRegistered, .notificationUnsupported:
                continue
            default:
                Log.windows.debug("pid \(pid): cannot observe \(name, privacy: .public) (\(error.rawValue))")
                return nil
            }
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        return observer
    }
}
