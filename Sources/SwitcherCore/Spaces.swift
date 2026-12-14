import CoreGraphics

/// The WindowServer's identifier for a Space.
public struct SpaceID: Hashable, Sendable {
    public let raw: UInt64
    public init(_ raw: UInt64) { self.raw = raw }
}

/// Where a window is when it is not on a Space that is showing right now.
public enum OtherSpace: Hashable, Sendable {
    /// An ordinary desktop, numbered as in Mission Control.
    case desktop(Int)
    /// The Space of a full-screen window.
    case fullscreen
}

/// The Spaces that exist and which of them are showing (one per display).
public struct SpaceLayout: Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case desktop, fullscreen }

    public struct Space: Equatable, Sendable {
        public var id: SpaceID
        public var kind: Kind
        public init(_ id: SpaceID, _ kind: Kind) {
            self.id = id
            self.kind = kind
        }
    }

    public struct Display: Equatable, Sendable {
        public var spaces: [Space]
        public var current: SpaceID
        public init(spaces: [Space], current: SpaceID) {
            self.spaces = spaces
            self.current = current
        }
    }

    public let all: [Space]
    public let showing: Set<SpaceID>
    private let places: [SpaceID: OtherSpace]

    public init(displays: [Display] = []) {
        all = displays.flatMap(\.spaces)
        showing = Set(displays.map(\.current))
        // Mission Control numbers desktops across displays and skips full-screen Spaces.
        var number = 0
        var places: [SpaceID: OtherSpace] = [:]
        for space in all {
            switch space.kind {
            case .desktop:
                number += 1
                places[space.id] = .desktop(number)
            case .fullscreen:
                places[space.id] = .fullscreen
            }
        }
        self.places = places
    }

    /// Where a window on these Spaces is, or nil when it is on a Space that is showing (which
    /// includes windows on all desktops) or when nothing is known about its Spaces.
    public func otherSpace(for spaces: [SpaceID]) -> OtherSpace? {
        guard !spaces.contains(where: showing.contains) else { return nil }
        return spaces.lazy.compactMap { places[$0] }.first
    }
}

/// Every window the WindowServer has, by owner and Space, at one moment.
public struct WindowCensus: Equatable, Sendable {
    public struct Entry: Equatable, Sendable {
        public var pid: Int32
        public var spaces: [SpaceID]
        /// False for windows that are minimised, belong to a hidden app, or were closed while the
        /// app keeps them in memory. The WindowServer cannot tell these apart.
        public var isVisible: Bool
        public var size: CGSize

        public init(pid: Int32, spaces: [SpaceID], isVisible: Bool, size: CGSize = CGSize(width: 800, height: 600)) {
            self.pid = pid
            self.spaces = spaces
            self.isVisible = isVisible
            self.size = size
        }
    }

    public var layout: SpaceLayout
    public var windows: [WindowID: Entry]
    /// Windows that float above ordinary ones, which have no entry.
    public var floating: Set<WindowID>

    public init(layout: SpaceLayout, windows: [WindowID: Entry], floating: Set<WindowID> = []) {
        self.floating = floating
        self.layout = layout
        self.windows = windows
    }
}

/// Combines what an app says about its windows, which covers only the Spaces that are showing,
/// with the WindowServer's census, which covers all of them but cannot describe a window.
public enum WindowReconciler {
    /// Windows of `pid` that the app did not list but that may be real windows elsewhere, most
    /// promising first: ones already known, then unknown ones.
    public static func lookups(
        pid: Int32, listed: Set<WindowID>, known: Set<WindowID>, census: WindowCensus
    ) -> [WindowID] {
        census.windows
            .filter { id, entry in
                guard entry.pid == pid, !listed.contains(id) else { return false }
                if known.contains(id) { return true }
                // An unknown window that is not visible is almost always a closed one; an unknown
                // one on a showing Space was left out by its app for a reason.
                return entry.isVisible && census.layout.otherSpace(for: entry.spaces) != nil
                    && entry.size.width >= WindowAdmission.minimumSize.width
                    && entry.size.height >= WindowAdmission.minimumSize.height
            }
            .map(\.key)
            .sorted { a, b in
                let (knownA, knownB) = (known.contains(a), known.contains(b))
                return knownA == knownB ? a.raw < b.raw : knownA
            }
    }

    /// Whether a hidden app may have windows on other Spaces that it did not mention and that were
    /// never seen. They look just like closed ones until the app is shown.
    public static func mayHideMore(pid: Int32, listed: Set<WindowID>, known: Set<WindowID>, census: WindowCensus) -> Bool {
        census.windows.contains { id, entry in
            entry.pid == pid && !listed.contains(id) && !known.contains(id)
                && entry.size.width >= WindowAdmission.minimumSize.width && entry.size.height >= WindowAdmission.minimumSize.height
        }
    }

    /// Windows an app listed that are tabs behind another one.
    ///
    /// Usually an app lists only the tab in front. While the window is minimised, or the app
    /// hidden, it lists all of them, but the WindowServer still knows only the one in front.
    public static func tabsBehind(_ listed: [WindowFacts], census: WindowCensus, appIsHidden: Bool) -> Set<WindowID> {
        let away = listed.filter { $0.isMinimized || appIsHidden }
        let (known, unknown) = (away.filter { census.windows[$0.id] != nil }, away.filter { census.windows[$0.id] == nil && !census.floating.contains($0.id) })
        // Tabs of one window have one size. Without such a window it may be something else.
        return Set(unknown.filter { tab in known.contains { $0.size == tab.size && $0.isMinimized == tab.isMinimized } }.map(\.id))
    }

    public enum Verdict: Equatable, Sendable {
        /// A real window, described by these facts.
        case list(WindowFacts)
        /// It exists but was not described: keep what is known, add nothing.
        case keepIfKnown
        /// Closed.
        case drop
    }

    /// What to do with a looked-up window. `facts` is nil when there was no answer about it.
    /// - Parameter isElsewhere: no Space the window is on is showing.
    public static func verdict(
        facts: WindowFacts?, entry: WindowCensus.Entry, isElsewhere: Bool, appIsHidden: Bool
    ) -> Verdict {
        if let facts {
            return entry.isVisible || facts.isMinimized || appIsHidden ? .list(facts) : .drop
        }
        // The app lists its windows on showing Spaces itself, so one that is missing there and
        // does not answer has closed. The same goes for one that is no longer visible elsewhere.
        return appIsHidden || (entry.isVisible && isElsewhere) ? .keepIfKnown : .drop
    }
}

/// Follows one switch to another Space and decides whether focus must be corrected, because macOS
/// sometimes gives it to a different window of the same app.
///
/// It only ever helps the switch to finish. Once the chosen window has had focus, or the user has
/// visibly gone elsewhere, it leaves focus alone.
public struct FocusRepair: Sendable {
    public enum Decision: Equatable, Sendable { case arrived, retry, leaveAlone }

    private let target: WindowID
    private let targetPID: Int32
    /// The app that was in front when the user committed.
    private let originPID: Int32?
    private var reachedApp = false
    private var isFinished = false

    public init(target: WindowID, targetPID: Int32, originPID: Int32?) {
        self.target = target
        self.targetPID = targetPID
        self.originPID = originPID
    }

    /// Call often between checks: an origin app that is in front *again* means the user went back.
    public mutating func noteFrontmost(_ pid: Int32?) {
        if pid == targetPID { reachedApp = true }
    }

    /// - Parameter focusedWindow: the target app's focused window, nil when unknown.
    public mutating func check(frontmostPID: Int32?, focusedWindow: WindowID?, userClicked: Bool) -> Decision {
        guard !isFinished else { return .leaveAlone }
        defer { noteFrontmost(frontmostPID) }
        if frontmostPID == targetPID, focusedWindow == target {
            isFinished = true
            return .arrived
        }
        if !userClicked {
            if frontmostPID == targetPID { return .retry }
            if let originPID, frontmostPID == originPID, !reachedApp { return .retry }
        }
        isFinished = true
        return .leaveAlone
    }
}
