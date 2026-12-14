/// The switcher's model of which windows exist and how recently each was used.
///
/// A pure value type: system adapters feed it `Event`s, and the switcher reads `ordered`.
/// Order is most-recently-focused first; windows never focused follow in the front-to-back
/// order they were first seen in, then in discovery order.
public struct WindowCatalog: Sendable {
    public enum Event: Sendable {
        /// An app appeared or its facts (such as hidden) changed.
        case appUpdated(AppFacts)
        /// The user went to an app.
        case appActivated(pid: Int32)
        /// An app quit.
        case appRemoved(pid: Int32)
        /// An app was asked for its windows.
        case appScanned(pid: Int32, ScanResult)
        /// The system named this window as the one the user is now in.
        case windowFocused(WindowID)
        /// Keyboard focus went somewhere that is not a listed window (desktop, unlisted window).
        case focusLeftCatalog
        /// Front-to-back order of windows on screen, used only for windows never focused.
        case seedOrder([WindowID])
        /// The Spaces changed, or a different one is showing.
        case spacesChanged(SpaceLayout)
    }

    private struct Entry: Sendable {
        var facts: WindowFacts
        var focusStamp: UInt64?
        var discovery: UInt64
    }

    private var apps: [Int32: AppFacts] = [:]
    private var entries: [WindowID: Entry] = [:]
    /// Apps that have no window to switch to, according to the last complete answer.
    private var withoutWindows: Set<Int32> = []
    private var appStamps: [Int32: UInt64] = [:]
    private var seedRank: [WindowID: Int] = [:]
    private var spaces = SpaceLayout()
    private var focusClock: UInt64 = 0
    private var discoveryClock: UInt64 = 0
    /// A focus report for a window that has not been scanned yet.
    private var pendingFocus: WindowID?

    /// The listed window that has keyboard focus, if any.
    public private(set) var focusedWindow: WindowID?

    public init() {}

    /// Applies an event. Returns true when `ordered` or `focusedWindow` may have changed.
    @discardableResult
    public mutating func apply(_ event: Event) -> Bool {
        switch event {
        case .appUpdated(let app):
            guard apps[app.pid] != app else { return false }
            apps[app.pid] = app
            return true

        case .appActivated(let pid):
            focusClock += 1
            appStamps[pid] = focusClock
            return withoutWindows.contains(pid)

        case .appRemoved(let pid):
            withoutWindows.remove(pid)
            appStamps[pid] = nil
            let hadApp = apps.removeValue(forKey: pid) != nil
            let removed = removeWindows { $0.facts.pid == pid }
            return hadApp || removed

        case .appScanned(_, .noAnswer):
            return false

        case .spacesChanged(let layout):
            guard layout != spaces else { return false }
            spaces = layout
            // A window left behind on another Space cannot have the user's focus any more.
            if let focusedWindow, isElsewhere(focusedWindow) { self.focusedWindow = nil }
            return true

        case .appScanned(let pid, .answered(let reported, let undescribed, let isComplete)):
            let admitted = reported.filter { $0.pid == pid && WindowAdmission.admits($0) }
            let admittedIDs = Set(admitted.map(\.id))
            var changed = removeWindows { $0.facts.pid == pid && !admittedIDs.contains($0.facts.id) && undescribed[$0.facts.id] == nil }
            for (id, spaces) in undescribed where !spaces.isEmpty {
                guard let entry = entries[id], entry.facts.spaces != spaces else { continue }
                entries[id]?.facts.spaces = spaces
                changed = true
            }
            for facts in admitted {
                if var entry = entries[facts.id] {
                    guard entry.facts != facts else { continue }
                    entry.facts = facts
                    entries[facts.id] = entry
                } else {
                    discoveryClock += 1
                    entries[facts.id] = Entry(facts: facts, focusStamp: nil, discovery: discoveryClock)
                    if pendingFocus == facts.id { markFocused(facts.id) }
                }
                changed = true
            }
            let hasWindows = !undescribed.isEmpty || entries.values.contains { $0.facts.pid == pid }
            if hasWindows {
                withoutWindows.remove(pid)
            } else if isComplete, withoutWindows.insert(pid).inserted {
                changed = true
            }
            return changed

        case .windowFocused(let id):
            guard entries[id] != nil else {
                pendingFocus = id
                return false
            }
            // On an empty desktop the front app still names its window on the desktop it left.
            guard !isElsewhere(id) else { return false }
            guard focusedWindow != id || ordered.first?.id != id else { return false }
            markFocused(id)
            return true

        case .focusLeftCatalog:
            pendingFocus = nil
            guard focusedWindow != nil else { return false }
            focusedWindow = nil
            return true

        case .seedOrder(let ids):
            seedRank = Dictionary(ids.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
            return true
        }
    }

    /// Windows in the order the switcher offers them.
    public var ordered: [WindowSnapshot] {
        entries.values.sorted { precedes($0, $1) }.compactMap { entry in
            guard let app = apps[entry.facts.pid] else { return nil }
            return WindowSnapshot(
                id: entry.facts.id, pid: entry.facts.pid, appName: app.name, title: entry.facts.title,
                size: entry.facts.size, isMinimized: entry.facts.isMinimized, isAppHidden: app.isHidden,
                isFullscreen: entry.facts.isFullscreen, otherSpace: spaces.otherSpace(for: entry.facts.spaces),
                bundleID: app.bundleID
            )
        }
    }

    /// Running apps that have no window, the one used last first.
    public var appsWithoutWindows: [WindowSnapshot] {
        withoutWindows.compactMap { apps[$0] }
            .sorted { a, b in
                let (x, y) = (appStamps[a.pid] ?? 0, appStamps[b.pid] ?? 0)
                return x == y ? (a.name, a.pid) < (b.name, b.pid) : x > y
            }
            .map(WindowSnapshot.init(app:))
    }

    public func isRunning(_ pid: Int32) -> Bool { apps[pid] != nil }

    /// Whether the first window in `ordered` is the one with keyboard focus.
    public var firstHasFocus: Bool {
        guard let focusedWindow else { return false }
        return ordered.first?.id == focusedWindow
    }

    public func contains(_ id: WindowID) -> Bool { entries[id] != nil }

    private func isElsewhere(_ id: WindowID) -> Bool {
        entries[id].map { spaces.otherSpace(for: $0.facts.spaces) != nil } ?? false
    }

    private mutating func markFocused(_ id: WindowID) {
        focusClock += 1
        entries[id]?.focusStamp = focusClock
        focusedWindow = id
        pendingFocus = nil
    }

    private mutating func removeWindows(where shouldRemove: (Entry) -> Bool) -> Bool {
        let doomed = entries.filter { shouldRemove($0.value) }.map(\.key)
        for id in doomed {
            entries.removeValue(forKey: id)
            seedRank.removeValue(forKey: id)
            if focusedWindow == id { focusedWindow = nil }
        }
        return !doomed.isEmpty
    }

    private func precedes(_ a: Entry, _ b: Entry) -> Bool {
        switch (a.focusStamp, b.focusStamp) {
        case let (x?, y?): return x > y
        case (_?, nil): return true
        case (nil, _?): return false
        case (nil, nil):
            switch (seedRank[a.facts.id], seedRank[b.facts.id]) {
            case let (x?, y?): return x < y
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil): return a.discovery < b.discovery
            }
        }
    }
}
