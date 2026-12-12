import Foundation

/// Shows the switcher on screen.
@MainActor
public protocol SwitcherPresenting: AnyObject {
    func present(items: [WindowSnapshot], selection: Int?)
    func select(_ index: Int)
    func remove(at index: Int, selection: Int?)
    func dismiss()
}

/// Brings a window to the front and gives it keyboard focus.
@MainActor
public protocol WindowFocusing: AnyObject {
    func focus(_ window: WindowSnapshot)
}

/// The keyboard side of a session: keys that exist only while a session is open, and the
/// physical state of the hold modifier.
@MainActor
public protocol SessionInput: AnyObject {
    /// Start capturing session keys (Escape, arrows).
    func sessionDidBegin()
    /// Stop capturing session keys.
    func sessionDidEnd()
    /// Whether the hold modifier is physically down right now.
    var isHoldDown: Bool { get }
}

/// Read access to the window catalog.
@MainActor
public protocol CatalogProviding: AnyObject {
    var orderedWindows: [WindowSnapshot] { get }
    var focusedWindow: WindowID? { get }
    /// A cheap, non-blocking nudge to re-verify the catalog; called on every summon.
    func requestRefresh()
}

/// A scheduled action that can be cancelled.
@MainActor
public protocol Cancellable: AnyObject {
    func cancel()
}

/// Time and timers, injectable so sessions can be tested without waiting.
@MainActor
public protocol Scheduling: AnyObject {
    /// Monotonic seconds, comparable with key-press timestamps.
    var now: TimeInterval { get }
    func after(_ delay: TimeInterval, _ action: @escaping @MainActor () -> Void) -> Cancellable
    func every(_ interval: TimeInterval, _ action: @escaping @MainActor () -> Void) -> Cancellable
}
