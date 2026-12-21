import AppKit
import ApplicationServices
import AraCore
import SwitcherCore

/// Closes, minimises and otherwise acts on windows without bringing them forward.
///
/// Window actions go through the Accessibility API, off the main thread and apart from the queue
/// that switches windows, so an app that hangs holds nothing up. App actions are public AppKit
/// calls that return at once.
@MainActor
public final class WindowOperator: WindowActing {
    private let element: @MainActor (WindowID) -> AXUIElement?
    /// Called when an app may have changed, a little after each action.
    private let rescan: @MainActor (pid_t) -> Void
    /// Counts hide and show requests per app, so only the latest is judged by its result.
    private var visibilityRequests: [pid_t: Int] = [:]

    public init(element: @escaping @MainActor (WindowID) -> AXUIElement?, rescan: @escaping @MainActor (pid_t) -> Void) {
        self.element = element
        self.rescan = rescan
    }

    public func perform(
        _ action: WindowAction, on window: WindowSnapshot, completion: @escaping @MainActor (Bool) -> Void
    ) {
        switch action {
        case .hideApp:
            toggleHidden(window, completion)
        case .quitApp:
            finish(action, window.pid, accepted: quit(window), completion)
        case .close where NSApp.ownWindow(window) != nil:
            // Not from under an open panel.
            let isFree = NSApp.modalWindow == nil
            if isFree { NSApp.ownWindow(window)?.close() }
            finish(action, window.pid, accepted: isFree, completion)
        case .arrange:
            // The layout keys have their own arranger.
            finish(action, window.pid, accepted: false, completion)
        case .close, .minimize, .fullscreen:
            // Windows of AraUtils have no element, and can do neither of the other two.
            guard let element = element(window.id).map(AXElement.init) else {
                finish(action, window.pid, accepted: false, completion)
                return
            }
            DispatchQueue.global(qos: .userInitiated).async {
                let accepted = Self.perform(action, on: element, window)
                DispatchQueue.main.async { self.finish(action, window.pid, accepted: accepted, completion) }
            }
        }
    }

    private func finish(_ action: WindowAction, _ pid: pid_t, accepted: Bool, _ completion: @MainActor (Bool) -> Void) {
        Log.switcher.info("\(String(describing: action), privacy: .public): \(accepted ? "accepted" : "refused", privacy: .public)")
        if accepted {
            // Not every app announces these changes.
            for delay in [0.15, 0.6] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [rescan] in rescan(pid) }
            }
        } else {
            NSSound.beep()
        }
        completion(accepted)
    }

    /// `hide` and `unhide` often report failure although they work, so look at the result instead.
    private func toggleHidden(_ window: WindowSnapshot, _ completion: @escaping @MainActor (Bool) -> Void) {
        guard let application = NSRunningApplication(processIdentifier: window.pid) else {
            finish(.hideApp, window.pid, accepted: false, completion)
            return
        }
        let hidden = !application.isHidden
        let request = (visibilityRequests[window.pid] ?? 0) + 1
        visibilityRequests[window.pid] = request
        _ = hidden ? application.hide() : application.unhide()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            // A later press asked for the opposite; this one has nothing left to report.
            guard self.visibilityRequests[window.pid] == request else { return completion(true) }
            self.visibilityRequests[window.pid] = nil
            self.finish(.hideApp, window.pid, accepted: application.isHidden == hidden, completion)
        }
    }

    private func quit(_ window: WindowSnapshot) -> Bool {
        // Finder is part of the desktop; macOS offers no way to quit it either.
        guard let application = NSRunningApplication(processIdentifier: window.pid),
              application.bundleIdentifier != "com.apple.finder"
        else { return false }
        guard application != .current else {
            // An app cannot end itself that way. Later, so that the switcher has finished.
            DispatchQueue.main.async { NSApp.terminate(nil) }
            return true
        }
        return application.terminate()
    }

    private nonisolated static func perform(_ action: WindowAction, on element: AXElement, _ window: WindowSnapshot) -> Bool {
        switch action {
        case .close:
            var button: CFTypeRef?
            let found = AXUIElementCopyAttributeValue(element.ref, kAXCloseButtonAttribute as CFString, &button)
            guard found == .success, let button, CFGetTypeID(button) == AXUIElementGetTypeID() else { return false }
            return isAccepted(AXUIElementPerformAction(button as! AXUIElement, kAXPressAction as CFString))
        case .minimize:
            // macOS ignores this for full-screen windows without saying so.
            guard !window.isFullscreen else { return false }
            return set(kAXMinimizedAttribute, to: !window.isMinimized, on: element)
        case .fullscreen:
            guard !window.isMinimized else { return false }
            return set("AXFullScreen", to: !window.isFullscreen, on: element)
        case .hideApp, .quitApp, .arrange:
            return false
        }
    }

    private nonisolated static func set(_ attribute: String, to value: Bool, on element: AXElement) -> Bool {
        var settable = DarwinBoolean(false)
        guard AXUIElementIsAttributeSettable(element.ref, attribute as CFString, &settable) == .success, settable.boolValue
        else { return false }
        return isAccepted(AXUIElementSetAttributeValue(element.ref, attribute as CFString, value as CFBoolean))
    }

    /// An app that is slow to answer, for example because it is showing a question, may still act.
    private nonisolated static func isAccepted(_ error: AXError) -> Bool {
        error == .success || error == .cannotComplete
    }
}
