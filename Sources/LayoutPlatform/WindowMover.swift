import AppKit
import ApplicationServices
import AraCore
import LayoutCore

/// Moves and resizes windows of other apps through Accessibility, off the main thread.
///
/// Requests for one window run one after the other; a request still waiting when a newer one
/// arrives is dropped, so quick presses never queue up behind a slow app. Windows of different
/// apps do not wait for each other.
@MainActor
public final class WindowMover {
    public enum Job: Sendable {
        /// Give the window `frame`; if it keeps another size, align it for `placement` in `usable`.
        case frame(CGRect, placement: Placement, usable: CGRect)
        case minimize
    }

    public enum Result: Sendable, Equatable {
        /// The frame the window ended with.
        case moved(CGRect)
        case minimized
        /// Nothing changed: full screen, not movable, or gone.
        case refused
        /// A newer request for the same window replaced this one before it started.
        case superseded
    }

    private struct Pending {
        let job: Job
        let element: Element
        let completion: @MainActor (Result) -> Void
    }

    private var busy: Set<UInt32> = []
    private var waiting: [UInt32: Pending] = [:]

    public init() {}

    public func perform(
        _ job: Job, on element: AXUIElement, window: UInt32, completion: @escaping @MainActor (Result) -> Void
    ) {
        let pending = Pending(job: job, element: Element(element), completion: completion)
        guard busy.contains(window) else { return start(pending, window: window) }
        waiting.updateValue(pending, forKey: window)?.completion(.superseded)
    }

    private func start(_ pending: Pending, window: UInt32) {
        busy.insert(window)
        let job = pending.job, element = pending.element
        DispatchQueue.global(qos: .userInteractive).async {
            let result = Self.apply(job, to: element)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self.busy.remove(window)
                    pending.completion(result)
                    if let next = self.waiting.removeValue(forKey: window) { self.start(next, window: window) }
                }
            }
        }
    }

    // MARK: Accessibility, off the main thread

    struct Element: @unchecked Sendable {
        let ref: AXUIElement
        init(_ ref: AXUIElement) { self.ref = ref }
    }

    private nonisolated static func apply(_ job: Job, to element: Element) -> Result {
        let window = element.ref
        if bool(window, "AXFullScreen") == true { return .refused }
        switch job {
        case .minimize:
            guard isSettable(window, kAXMinimizedAttribute) else { return .refused }
            return isAccepted(AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanTrue)) ? .minimized : .refused
        case .frame(let target, let placement, let usable):
            return move(window, to: target, placement: placement, usable: usable)
        }
    }

    private nonisolated static func move(_ window: AXUIElement, to target: CGRect, placement: Placement, usable: CGRect) -> Result {
        guard isSettable(window, kAXPositionAttribute) else { return .refused }
        // Assistive tools switch this on, and apps then animate every change and lag behind.
        var pid: pid_t = 0
        AXUIElementGetPid(window, &pid)
        let app = AXUIElementCreateApplication(pid)
        let enhanced = bool(app, "AXEnhancedUserInterface") == true
        if enhanced { AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanFalse) }
        defer { if enhanced { AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue) } }

        let before = frame(of: window)
        let resizable = isSettable(window, kAXSizeAttribute)
        var intended = target
        if resizable {
            // Size first, so that a window going to a smaller screen is not cut short by the old
            // one; and again after moving, for apps that limit the size by the position.
            set(window, kAXSizeAttribute, size: target.size)
            set(window, kAXPositionAttribute, point: target.origin)
            set(window, kAXSizeAttribute, size: target.size)
        } else if let before {
            intended = LayoutGeometry.align(size: before.size, target: target, placement: placement, usable: usable)
            set(window, kAXPositionAttribute, point: intended.origin)
        }
        guard var received = frame(of: window) else { return .refused }
        if resizable, !sameSize(received.size, target.size) {
            let aligned = LayoutGeometry.align(size: received.size, target: target, placement: placement, usable: usable)
            if aligned.origin != received.origin {
                set(window, kAXPositionAttribute, point: aligned.origin)
                received = frame(of: window) ?? received
            }
        }
        // An app that ignores all of it.
        if let before, LayoutGeometry.matches(before, received, tolerance: 0.5), !LayoutGeometry.matches(before, intended, tolerance: 0.5) {
            return .refused
        }
        return .moved(received)
    }

    private nonisolated static func sameSize(_ a: CGSize, _ b: CGSize) -> Bool {
        abs(a.width - b.width) < 1 && abs(a.height - b.height) < 1
    }

    private nonisolated static func frame(of window: AXUIElement) -> CGRect? {
        var position = CGPoint.zero, size = CGSize.zero
        guard let positionValue = value(window, kAXPositionAttribute), AXValueGetValue(positionValue, .cgPoint, &position),
              let sizeValue = value(window, kAXSizeAttribute), AXValueGetValue(sizeValue, .cgSize, &size)
        else { return nil }
        return CGRect(origin: position, size: size)
    }

    private nonisolated static func value(_ element: AXUIElement, _ attribute: String) -> AXValue? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success, let value,
              CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        return (value as! AXValue)
    }

    private nonisolated static func bool(_ element: AXUIElement, _ attribute: String) -> Bool? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return (value as? NSNumber)?.boolValue
    }

    private nonisolated static func isSettable(_ element: AXUIElement, _ attribute: String) -> Bool {
        var settable = DarwinBoolean(false)
        return AXUIElementIsAttributeSettable(element, attribute as CFString, &settable) == .success && settable.boolValue
    }

    private nonisolated static func set(_ element: AXUIElement, _ attribute: String, point: CGPoint) {
        var point = point
        guard let value = AXValueCreate(.cgPoint, &point) else { return }
        AXUIElementSetAttributeValue(element, attribute as CFString, value)
    }

    private nonisolated static func set(_ element: AXUIElement, _ attribute: String, size: CGSize) {
        var size = size
        guard let value = AXValueCreate(.cgSize, &size) else { return }
        AXUIElementSetAttributeValue(element, attribute as CFString, value)
    }

    /// An app that is slow to answer may still act.
    private nonisolated static func isAccepted(_ error: AXError) -> Bool {
        error == .success || error == .cannotComplete
    }
}
