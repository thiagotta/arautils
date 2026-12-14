import CoreGraphics

/// The WindowServer's identifier for a window; stable for the window's lifetime.
public struct WindowID: Hashable, Sendable, CustomStringConvertible {
    public let raw: UInt32
    public init(_ raw: UInt32) { self.raw = raw }
    public var description: String { "w\(raw)" }

    /// Stands for an app without windows. The WindowServer does not count up to these numbers.
    public static func app(_ pid: Int32) -> WindowID { WindowID(1 << 31 | UInt32(bitPattern: pid)) }
}

/// What an app reported about one of its windows.
public struct WindowFacts: Equatable, Sendable {
    public var id: WindowID
    public var pid: Int32
    public var role: String
    public var subrole: String?
    public var title: String
    public var size: CGSize
    public var isMinimized: Bool
    public var isFullscreen: Bool
    /// The Spaces the window is on; empty when unknown.
    public var spaces: [SpaceID]

    public init(
        id: WindowID, pid: Int32, role: String = "AXWindow", subrole: String? = "AXStandardWindow",
        title: String, size: CGSize = CGSize(width: 800, height: 600),
        isMinimized: Bool = false, isFullscreen: Bool = false, spaces: [SpaceID] = []
    ) {
        self.id = id
        self.pid = pid
        self.spaces = spaces
        self.role = role
        self.subrole = subrole
        self.title = title
        self.size = size
        self.isMinimized = isMinimized
        self.isFullscreen = isFullscreen
    }
}

/// What the system reports about a running app.
public struct AppFacts: Equatable, Sendable {
    public var pid: Int32
    public var name: String
    public var bundleID: String?
    public var isHidden: Bool

    public init(pid: Int32, name: String, bundleID: String? = nil, isHidden: Bool = false) {
        self.pid = pid
        self.name = name
        self.bundleID = bundleID
        self.isHidden = isHidden
    }
}

/// The answer to "which windows does this app have?". An app that did not answer is not an app
/// with no windows, and the two must never be confused.
public enum ScanResult: Equatable, Sendable {
    /// `undescribed` holds windows that exist but that the app gave no facts for, with their
    /// Spaces if known (else empty): entries already listed stay, and no new ones are created.
    /// Without `isComplete` there may be more windows that nothing is known about.
    case answered([WindowFacts], undescribed: [WindowID: [SpaceID]] = [:], isComplete: Bool = true)
    case noAnswer
}

/// A window as offered by the switcher.
public struct WindowSnapshot: Equatable, Identifiable, Sendable {
    public enum State: Equatable, Sendable { case minimized, hidden, fullscreen }

    public var id: WindowID
    public var pid: Int32
    public var appName: String
    public var title: String
    public var size: CGSize
    public var isMinimized: Bool
    public var isAppHidden: Bool
    public var isFullscreen: Bool
    /// Where the window is, or nil when it is on a Space that is showing.
    public var otherSpace: OtherSpace?
    public var bundleID: String?
    /// This is not a window but a running app that has none to switch to.
    public private(set) var isApp = false

    /// An app without windows.
    public init(app: AppFacts) {
        self.init(id: .app(app.pid), pid: app.pid, appName: app.name, title: "", size: .zero, isAppHidden: app.isHidden, bundleID: app.bundleID)
        isApp = true
    }

    public init(
        id: WindowID, pid: Int32, appName: String, title: String, size: CGSize = CGSize(width: 800, height: 600),
        isMinimized: Bool = false, isAppHidden: Bool = false, isFullscreen: Bool = false, otherSpace: OtherSpace? = nil,
        bundleID: String? = nil
    ) {
        self.bundleID = bundleID
        self.otherSpace = otherSpace
        self.id = id
        self.pid = pid
        self.appName = appName
        self.title = title
        self.size = size
        self.isMinimized = isMinimized
        self.isAppHidden = isAppHidden
        self.isFullscreen = isFullscreen
    }

    /// The label shown on the tile: the window title, or the app name when there is none.
    public var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? appName : trimmed
    }

    /// The single state shown as a badge, by priority.
    public var state: State? {
        if isMinimized { return .minimized }
        if isAppHidden { return .hidden }
        if isFullscreen { return .fullscreen }
        return nil
    }

    /// The number of the desktop the window is on, when that desktop is not showing. A minimised
    /// window is in the Dock and comes back on the current desktop, so it has none.
    public var otherDesktop: Int? {
        guard !isMinimized, !isFullscreen, case .desktop(let number) = otherSpace else { return nil }
        return number
    }

    /// Width divided by height, or nil when the size is unknown.
    public var aspectRatio: CGFloat? {
        // An app has only its icon to show.
        isApp ? 1 : size.width > 0 && size.height > 0 ? size.width / size.height : nil
    }
}

/// Decides whether something an app reports as a window is a window a person would switch to.
public enum WindowAdmission {
    public static let minimumSize = CGSize(width: 100, height: 50)

    public static func admits(_ facts: WindowFacts) -> Bool {
        guard facts.role == "AXWindow" else { return false }
        // Minimised windows can report a collapsed size; their real size is irrelevant here.
        if !facts.isMinimized,
           facts.size.width < minimumSize.width || facts.size.height < minimumSize.height {
            return false
        }
        switch facts.subrole {
        case "AXStandardWindow":
            return true
        case "AXDialog":
            return !facts.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        default:
            // Floating palettes, system dialogs, sheets-as-windows and unknown surfaces.
            return false
        }
    }
}

/// The spoken description of the selected tile for assistive technology.
public enum SelectionAnnouncement {
    public static func text(for tab: BrowserTab, position: Int, total: Int) -> String {
        var parts = [tab.displayTitle]
        if !tab.displayAddress.isEmpty, tab.displayAddress != tab.displayTitle { parts.append(tab.displayAddress) }
        return (parts + ["Tab in \(tab.browserName)", "\(position) of \(total)"]).joined(separator: ", ")
    }

    public static func text(for window: WindowSnapshot, badge: String? = nil, position: Int, total: Int) -> String {
        var parts = [window.appName]
        if let badge { parts.append(DockBadge.spoken(badge)) }
        if window.isApp { parts.append("App") }
        if window.displayTitle != window.appName { parts.append(window.displayTitle) }
        switch window.state {
        case .minimized: parts.append("Minimized")
        case .hidden: parts.append("Hidden")
        case .fullscreen: parts.append("Full screen")
        case nil: break
        }
        if let desktop = window.otherDesktop { parts.append("Desktop \(desktop)") }
        parts.append("\(position) of \(total)")
        return parts.joined(separator: ", ")
    }
}
