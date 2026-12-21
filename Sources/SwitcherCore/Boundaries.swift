import AraCore
import CoreGraphics
import Foundation

/// Shows the switcher on screen.
@MainActor
public protocol SwitcherPresenting: AnyObject {
    /// Puts the panel on screen. `thumbnails` is nil when thumbnails are switched off (tiles are
    /// then uniform and show icons); otherwise it holds the images already cached, possibly none.
    func present(items: [WindowSnapshot], selection: Int?, thumbnails: [WindowID: CGImage]?)
    func select(_ index: Int)
    /// Removes a tile; the thumbnails already shown stay.
    func remove(at index: Int, selection: Int?)
    /// Replaces one tile's picture in place, without moving anything.
    func setThumbnail(_ image: CGImage, for window: WindowID)
    /// Shows a window's new state in place, without moving anything.
    func update(_ window: WindowSnapshot, at index: Int)
    /// Shows whether releasing the hold modifier will switch to the selection.
    func setArmed(_ isArmed: Bool)
    /// The index reached by moving `delta` rows from `index` in the layout on screen, or nil at
    /// the edge or when nothing is shown.
    func index(from index: Int, movingRows delta: Int) -> Int?
    /// Adds a search field to the panel on screen and gives it the keyboard.
    /// - Parameters:
    ///   - held: the modifiers still held from opening the switcher, which do not belong to what is
    ///     typed until they are let go.
    ///   - includesTabs: whether browser tabs can be found, too.
    func beginSearch(held: Modifiers, includesTabs: Bool)
    /// Shows what a search found. `afterRemoval` when a window went, so that the second half of a
    /// double click does not hit what took its place.
    func show(_ results: SearchResults, selection: Int?, afterRemoval: Bool)
    /// The badges that apps have in the Dock, by process. Shown in place, without moving anything.
    func setBadges(_ badges: [Int32: String])
    /// Offers to allow these browsers, whose tabs are missing from the results.
    func offerTabs(of browsers: [String])
    /// Takes the panel away. After a search, the keyboard goes back to the app in front.
    func dismiss()
}

/// The tabs of browsers that the user allowed AraUtils to ask.
@MainActor
public protocol BrowserTabProviding: AnyObject {
    /// Asks the browsers that these windows belong to for their tabs, in the background.
    /// - Parameters:
    ///   - deliver: called once for each browser that answered.
    ///   - undecided: called once with the browsers the user has not decided on, if any.
    func load(
        _ windows: [WindowSnapshot], deliver: @escaping @MainActor (Int32, [BrowserTab]) -> Void,
        undecided: @escaping @MainActor ([String]) -> Void
    )
    /// Drops what has not been delivered yet.
    func cancelLoading()
    /// Makes the tab the active one of its window. `raisesWindow` when nobody else brings the
    /// window to the front.
    func open(_ tab: BrowserTab, raisesWindow: Bool)
}

/// Pictures of windows. Reading the cache is instant; capturing happens elsewhere and reports
/// back on the main actor.
@MainActor
public protocol ThumbnailProviding: AnyObject {
    /// False when the user has not allowed screen recording; nothing is captured then.
    var isEnabled: Bool { get }
    func cached(for window: WindowID) -> CGImage?
    /// Captures these windows in the order given, replacing any refresh still running.
    /// `deliver` is called once per captured window.
    func refresh(
        _ windows: [WindowSnapshot], maxPixelHeight: Int,
        deliver: @escaping @MainActor (WindowID, CGImage) -> Void
    )
    /// Stops the running refresh; captures that finish afterwards are not delivered.
    func cancelRefresh()
    /// Releases images of windows that no longer exist.
    func prune(keeping alive: Set<WindowID>)
}

/// The badges that apps have in the Dock.
@MainActor
public protocol BadgeProviding: AnyObject {
    /// The last ones known, by process.
    var badges: [Int32: String] { get }
    /// Looks again in the background. `deliver` is called only if the Dock answered.
    func refresh(_ deliver: @escaping @MainActor ([Int32: String]) -> Void)
}

/// Opens files in an app of the user's choice.
@MainActor
public protocol FileOpening: AnyObject {
    func open(_ files: [URL], in app: Int32)
}

/// Brings a window to the front and gives it keyboard focus. For an app without windows it does
/// what a click in the Dock does.
@MainActor
public protocol WindowFocusing: AnyObject {
    func focus(_ window: WindowSnapshot)
}

/// Carries out window actions. What really happened is reported by the catalog.
@MainActor
public protocol WindowActing: AnyObject {
    /// `completion` is called once, with false when the window or app does not support the action.
    func perform(_ action: WindowAction, on window: WindowSnapshot, completion: @escaping @MainActor (Bool) -> Void)
}

/// Arranges windows with the layout keys. What really happened shows in the window itself.
@MainActor
public protocol WindowArranging: AnyObject {
    /// `completion` is called once, with false when the window cannot be arranged that way.
    func arrange(_ arrow: Arrow, otherScreen: Bool, window: WindowSnapshot, completion: @escaping @MainActor (Bool) -> Void)
}

/// The keyboard side of a session: keys that exist only while a session is open, and the
/// physical state of the hold modifier.
@MainActor
public protocol SessionInput: AnyObject {
    /// Start capturing session keys (Escape, arrows). From now on the keys to hold are those of
    /// this scope's shortcut.
    func sessionDidBegin(_ scope: SwitcherScope)
    /// Stop capturing session keys.
    func sessionDidEnd()
    /// Leave the keys to the search field, and return the modifiers of the session still held.
    func searchDidBegin() -> Modifiers
    /// Whether the hold modifier is physically down right now.
    var isHoldDown: Bool { get }
}

/// Read access to the window catalog.
@MainActor
public protocol CatalogProviding: AnyObject {
    var orderedWindows: [WindowSnapshot] { get }
    var focusedWindow: WindowID? { get }
    /// The process of the app in front.
    var frontmostApp: Int32? { get }
    /// Running apps that have no window, in the order they are offered.
    var appsWithoutWindows: [WindowSnapshot] { get }
    func isRunning(_ pid: Int32) -> Bool
    /// A cheap, non-blocking nudge to re-verify the catalog; called on every summon.
    func requestRefresh()
}

/// Knows which screen windows are on.
@MainActor
public protocol ScreenLocating: AnyObject {
    /// Those of `windows` that are on the screen in use, or nil when that is not known or there is
    /// only one screen.
    func windowsOnActiveScreen(among windows: [WindowID]) -> Set<WindowID>?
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
