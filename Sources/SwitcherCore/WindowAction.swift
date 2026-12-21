import AraCore

/// Something the user can do to a window, or to its app, without leaving the switcher.
public enum WindowAction: Hashable, Sendable, CaseIterable {
    case close
    /// Minimise, or restore when already minimised.
    case minimize
    /// Enter full screen, or leave it.
    case fullscreen
    /// Hide the app, or show it when already hidden.
    case hideApp
    case quitApp
    /// The layout keys: a half, a quarter, the whole screen or another screen.
    case arrange(Arrow, otherScreen: Bool)

    /// The actions with a key and a button of their own.
    public static var allCases: [WindowAction] { [.close, .minimize, .fullscreen, .hideApp, .quitApp] }

    /// How long to wait for the window to go before concluding that it stays, for example because
    /// its app asks about unsaved changes. Nil for actions that leave the window in the list.
    public var patience: Double? {
        switch self {
        case .close: 1
        case .quitApp: 3
        case .minimize, .fullscreen, .hideApp, .arrange: nil
        }
    }

    /// What can be done to a window, or to an app that has none.
    public static func available(for window: WindowSnapshot) -> [WindowAction] {
        window.isApp ? [.hideApp, .quitApp] : allCases
    }

    /// The action's name for this window, as spoken by VoiceOver and shown in tooltips.
    public func title(for window: WindowSnapshot) -> String {
        switch self {
        case .close: "Close"
        case .minimize: window.isMinimized ? "Restore" : "Minimize"
        case .fullscreen: window.isFullscreen ? "Exit Full Screen" : "Enter Full Screen"
        case .hideApp: window.isAppHidden ? "Show App" : "Hide App"
        case .quitApp: "Quit App"
        case .arrange: "Arrange"
        }
    }
}
