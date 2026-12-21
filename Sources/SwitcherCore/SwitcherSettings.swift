import AraCore
import CoreGraphics
import Foundation

/// Everything the user can adjust about the switcher.
///
/// Reads and writes plain property-list values. Whatever is missing or makes no sense becomes the
/// default, so a damaged preference can never leave the switcher unusable.
public struct SwitcherSettings: Equatable, Sendable {
    public enum Size: String, CaseIterable, Sendable { case small, medium, large }

    public static let defaultShortcut = KeyCombo(keyCode: KeyCode.tab, modifiers: .option)
    public static let showDelays: [TimeInterval] = [0, 0.1, 0.2, 0.3]

    /// For each, the modifiers are held and the key is tapped to step through the windows. There is
    /// always one for all windows; the others are optional.
    public private(set) var shortcuts: [SwitcherScope: KeyCombo] = [.allWindows: SwitcherSettings.defaultShortcut]
    /// The one for all windows.
    public var shortcut: KeyCombo { shortcuts[.allWindows] ?? Self.defaultShortcut }
    public var filter = WindowFilter()
    /// In the order they were added, one per app.
    public var exceptions: [AppException] = []
    public var size = Size.medium
    public var showDelay: TimeInterval = 0.1
    /// Whether searching finds browser tabs as well as windows.
    public var findsTabs = true

    public init() {}

    /// Without a shortcut, the one for all windows goes back to the default.
    public mutating func setShortcut(_ shortcut: KeyCombo?, for scope: SwitcherScope) {
        shortcuts[scope] = shortcut ?? (scope == .allWindows ? Self.defaultShortcut : nil)
    }

    private enum Key {
        static func shortcut(_ scope: SwitcherScope) -> (keyCode: String, modifiers: String) {
            let prefix = scope == .allWindows ? "switcher.shortcut" : "switcher.shortcut.\(scope.rawValue)"
            return (prefix + ".keyCode", prefix + ".modifiers")
        }
        static let exceptions = "switcher.exceptions"
        static let minimized = "switcher.shows.minimized"
        static let hidden = "switcher.shows.hiddenApps"
        static let otherDesktops = "switcher.shows.otherDesktops"
        static let apps = "switcher.shows.appsWithoutWindows"
        static let size = "switcher.size"
        static let showDelay = "switcher.showDelay"
        static let findsTabs = "switcher.search.browserTabs"
    }

    public init(reading value: (String) -> Any?) {
        for scope in SwitcherScope.allCases {
            let key = Key.shortcut(scope)
            guard let keyCode = value(key.keyCode) as? Int, let modifiers = value(key.modifiers) as? Int,
                  let code = UInt32(exactly: keyCode), code < 128, let raw = UInt8(exactly: modifiers), raw < 16
            else { continue }
            let combo = KeyCombo(keyCode: code, modifiers: Modifiers(rawValue: raw))
            if ShortcutRules.problem(with: combo, for: scope, others: shortcuts) == nil { shortcuts[scope] = combo }
        }
        for entry in value(Key.exceptions) as? [[String: String]] ?? [] {
            guard let exception = AppException(stored: entry),
                  !exceptions.contains(where: { $0.bundleID == exception.bundleID }) else { continue }
            exceptions.append(exception)
        }
        filter.showsMinimized = value(Key.minimized) as? Bool ?? filter.showsMinimized
        filter.showsHiddenApps = value(Key.hidden) as? Bool ?? filter.showsHiddenApps
        filter.showsOtherDesktops = value(Key.otherDesktops) as? Bool ?? filter.showsOtherDesktops
        filter.showsAppsWithoutWindows = value(Key.apps) as? Bool ?? filter.showsAppsWithoutWindows
        findsTabs = value(Key.findsTabs) as? Bool ?? findsTabs
        size = (value(Key.size) as? String).flatMap(Size.init) ?? size
        if let delay = value(Key.showDelay) as? Double, let known = Self.showDelays.first(where: { abs($0 - delay) < 0.001 }) {
            showDelay = known
        }
    }

    public var stored: [String: Any] {
        var values: [String: Any] = [
            Key.exceptions: exceptions.map(\.stored), Key.minimized: filter.showsMinimized, Key.hidden: filter.showsHiddenApps,
            Key.otherDesktops: filter.showsOtherDesktops, Key.size: size.rawValue, Key.showDelay: showDelay,
            Key.findsTabs: findsTabs, Key.apps: filter.showsAppsWithoutWindows,
        ]
        for scope in SwitcherScope.allCases {
            let key = Key.shortcut(scope), shortcut = shortcuts[scope]
            // -1 is no key, which reads back as no shortcut.
            values[key.keyCode] = shortcut.map { Int($0.keyCode) } ?? -1
            values[key.modifiers] = Int(shortcut?.modifiers.rawValue ?? 0)
        }
        return values
    }

    /// What the switcher leaves out, including the windows of excepted apps.
    public var effectiveFilter: WindowFilter {
        var filter = self.filter
        filter.leftOutApps = apps(treated: .hidesWindows)
        return filter
    }

    public func apps(treated treatment: AppException.Treatment) -> Set<String> {
        Set(exceptions.filter { $0.treatment == treatment }.map(\.bundleID))
    }
}

/// Which of the open windows the switcher offers.
public struct WindowFilter: Equatable, Sendable {
    public var showsMinimized = true
    public var showsHiddenApps = true
    /// Windows on desktops that are not showing, and full-screen windows.
    public var showsOtherDesktops = true
    /// Apps that run without a window, after the windows. A search finds them in any case.
    public var showsAppsWithoutWindows = false
    /// Bundle identifiers of apps whose windows are not listed.
    public var leftOutApps: Set<String> = []

    public init() {}

    public func admits(_ window: WindowSnapshot, for scope: SwitcherScope = .allWindows) -> Bool {
        // Asking for the windows of the active app means that app, whichever it is.
        if scope != .activeApp, let app = window.bundleID, leftOutApps.contains(app) { return false }
        if window.isAppHidden, !showsHiddenApps { return false }
        // A minimised window comes back on the current desktop, wherever it was before.
        if window.isMinimized { return showsMinimized }
        return showsOtherDesktops || window.otherSpace == nil
    }
}

/// Which key combinations can open the switcher.
public enum ShortcutRules {
    public enum Problem: Equatable, Sendable {
        /// Nothing to hold while choosing.
        case needsModifier
        /// ⇧ steps backwards.
        case includesShift
        /// The key does something else while the switcher is open.
        case usedInSwitcher
        /// Another of the switcher's shortcuts.
        case usedFor(SwitcherScope)
        /// macOS uses this combination, or the same one with ⇧, which steps backwards.
        case usedByMacOS(KeyCombo)
        /// ⌘ and a letter, such as ⌘C: nearly every app needs these.
        case everyday
        /// Its modifiers include those that arrange windows with the arrow keys, which the
        /// switcher uses to move between rows.
        case usedForLayout(Modifiers)
    }

    private static let navigationKeys: Set<UInt32> = [
        KeyCode.escape, KeyCode.leftArrow, KeyCode.rightArrow, KeyCode.upArrow, KeyCode.downArrow,
    ]

    /// - Parameters:
    ///   - actionKeys: the keys that act on windows, in the current keyboard layout.
    ///   - letterKeys: the keys that type letters, in the current keyboard layout.
    ///   - system: the shortcuts macOS uses itself and cannot give up.
    ///   - scope: what the shortcut is for.
    ///   - others: all shortcuts in use; the one for `scope` is about to be replaced.
    ///   - layoutModifiers: those held with the arrows to arrange windows, if that is on.
    public static func problem(
        with combo: KeyCombo, for scope: SwitcherScope = .allWindows, others: [SwitcherScope: KeyCombo] = [:], actionKeys: Set<UInt32> = [], letterKeys: Set<UInt32> = [], system: Set<KeyCombo> = [],
        layoutModifiers: Modifiers? = nil
    ) -> Problem? {
        if combo.modifiers.isDisjoint(with: [.command, .option, .control]) { return .needsModifier }
        if combo.modifiers.contains(.shift) { return .includesShift }
        if navigationKeys.contains(combo.keyCode) || actionKeys.contains(combo.keyCode) { return .usedInSwitcher }
        if let other = SwitcherScope.allCases.first(where: { $0 != scope && others[$0] == combo }) { return .usedFor(other) }
        if let layoutModifiers, layoutModifiers.isSubset(of: combo.modifiers) { return .usedForLayout(layoutModifiers) }
        if let used = [combo, combo.adding(.shift)].first(where: system.contains) { return .usedByMacOS(used) }
        if combo.modifiers == .command, letterKeys.contains(combo.keyCode) { return .everyday }
        return nil
    }

    /// The combinations used inside the switcher, while this shortcut's modifiers are held, that
    /// macOS may keep for itself.
    public static func contested(
        by combo: KeyCombo, actionKeys: [UInt32], system: Set<KeyCombo>
    ) -> [KeyCombo] {
        ([KeyCode.escape, KeyCode.leftArrow, KeyCode.rightArrow, KeyCode.upArrow, KeyCode.downArrow] + actionKeys)
            .map { KeyCombo(keyCode: $0, modifiers: combo.modifiers) }
            .filter(system.contains)
    }
}

extension TileMetrics {
    public init(size: SwitcherSettings.Size) {
        self.init()
        switch size {
        case .small: slotHeights = [88, 72]
        case .medium: break
        case .large: slotHeights = [160, 136, 112, 88, 72]
        }
    }
}
