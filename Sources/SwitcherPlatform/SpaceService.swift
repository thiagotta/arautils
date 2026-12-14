import AraCore
import AraPlatform
import CoreGraphics
import Foundation
import os
import SwitcherCore

/// Asks the WindowServer which Spaces exist and which windows are on them. Needs no permission.
/// A census takes a few milliseconds, so call it off the main thread.
public enum SpaceService {
    public struct Sample: Sendable {
        public var census: WindowCensus
        /// System uptime when the census was started.
        public var time: TimeInterval
    }

    private static let latest = OSAllocatedUnfairLock<Sample?>(initialState: nil)

    /// A census taken at or after `time`. Scans started together share one: the first takes it
    /// while the others wait. Nil when macOS does not answer or the private symbols are gone.
    public static func census(notBefore time: TimeInterval) -> Sample? {
        latest.withLock { latest in
            if let latest, latest.time >= time { return latest }
            let started = ProcessInfo.processInfo.systemUptime
            // A Space can disappear between two questions, for example when leaving full screen.
            guard let census = take() ?? take() else {
                if isSupported { Log.windows.error("The WindowServer gave no answer about Spaces") }
                return nil
            }
            let milliseconds = (ProcessInfo.processInfo.systemUptime - started) * 1000
            Log.windows.debug("Window census took \(milliseconds, format: .fixed(precision: 1)) ms")
            let sample = Sample(census: census, time: started)
            latest = sample
            return sample
        }
    }

    /// Options for `CGSCopyWindowsWithOptionsAndTags`, established by experiment on macOS 26.6.
    private static let visibleWindows: UInt32 = 2
    private static let allWindows: UInt32 = 7

    /// False when this macOS lacks the private functions. A missing census is then permanent;
    /// otherwise it is a passing failure and says nothing about which windows exist.
    public static let isSupported = PrivateSymbols.mainConnection != nil
        && PrivateSymbols.copyDisplaySpaces != nil && PrivateSymbols.copyWindows != nil

    /// Whether a window is on a Space that is not showing right now; nil when unknown.
    public static func isElsewhere(_ window: WindowID) -> Bool? {
        guard let layout = currentLayout() else { return nil }
        let on = layout.all.map(\.id).filter { windows(on: $0, allWindows)?.contains(window) == true }
        return on.isEmpty ? nil : layout.otherSpace(for: on) != nil
    }

    private static func currentLayout() -> SpaceLayout? {
        guard let connection = PrivateSymbols.mainConnection?(),
              let displays = PrivateSymbols.copyDisplaySpaces?(connection)?.takeRetainedValue() as? [[String: Any]]
        else { return nil }
        let layout = layout(from: displays)
        return layout.all.isEmpty ? nil : layout
    }

    private static func windows(on space: SpaceID, _ options: UInt32) -> [WindowID]? {
        guard let connection = PrivateSymbols.mainConnection?(), let copyWindows = PrivateSymbols.copyWindows else { return nil }
        var setTags: UInt64 = 0, clearTags: UInt64 = 0
        let spaces = [NSNumber(value: space.raw)] as CFArray
        let list = copyWindows(connection, 0, spaces, options, &setTags, &clearTags)?.takeRetainedValue()
        return (list as? [NSNumber])?.map { WindowID($0.uint32Value) }
    }

    private static func take() -> WindowCensus? {
        guard let layout = currentLayout() else { return nil }

        guard let info = CGWindowListCopyWindowInfo(.optionAll, kCGNullWindowID) as? [[String: Any]] else { return nil }
        var details: [WindowID: (pid: Int32, size: CGSize)] = [:]
        var floating: Set<WindowID> = []
        for window in info {
            guard let number = window[kCGWindowNumber as String] as? UInt32 else { continue }
            guard (window[kCGWindowLayer as String] as? Int) == 0 else {
                floating.insert(WindowID(number))
                continue
            }
            guard let pid = window[kCGWindowOwnerPID as String] as? Int32,
                  let bounds = window[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds)
            else { continue }
            details[WindowID(number)] = (pid, frame.size)
        }

        var entries: [WindowID: WindowCensus.Entry] = [:]
        for space in layout.all {
            // No answer for one Space would look like all its windows had closed.
            guard let all = windows(on: space.id, allWindows), let visible = windows(on: space.id, visibleWindows) else { return nil }
            let visibleIDs = Set(visible)
            for id in visibleIDs.union(all) {
                guard let detail = details[id] else { continue }
                var entry = entries[id] ?? WindowCensus.Entry(pid: detail.pid, spaces: [], isVisible: false, size: detail.size)
                entry.spaces.append(space.id)
                entry.isVisible = entry.isVisible || visibleIDs.contains(id)
                entries[id] = entry
            }
        }
        return WindowCensus(layout: layout, windows: entries, floating: floating)
    }

    private static func layout(from displays: [[String: Any]]) -> SpaceLayout {
        func id(_ space: [String: Any]?) -> SpaceID? { (space?["id64"] as? NSNumber).map { SpaceID($0.uint64Value) } }
        return SpaceLayout(displays: displays.compactMap { display in
            guard let current = id(display["Current Space"] as? [String: Any]),
                  let spaces = display["Spaces"] as? [[String: Any]]
            else { return nil }
            return SpaceLayout.Display(spaces: spaces.compactMap { space in
                // Type 0 is an ordinary desktop; 4 is the Space of full-screen or tiled windows.
                id(space).map { .init($0, (space["type"] as? NSNumber)?.intValue == 0 ? .desktop : .fullscreen) }
            }, current: current)
        })
    }
}
