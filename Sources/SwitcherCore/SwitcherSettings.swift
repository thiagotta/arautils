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

    /// The modifiers are held; the key is tapped to step through the windows.
    public var shortcut = SwitcherSettings.defaultShortcut
    public var filter = WindowFilter()
    public var size = Size.medium
    public var showDelay: TimeInterval = 0.1

    public init() {}

    private enum Key {
        static let keyCode = "switcher.shortcut.keyCode"
        static let modifiers = "switcher.shortcut.modifiers"
        static let minimized = "switcher.shows.minimized"
        static let hidden = "switcher.shows.hiddenApps"
        static let otherDesktops = "switcher.shows.otherDesktops"
        static let size = "switcher.size"
        static let showDelay = "switcher.showDelay"
    }

    public init(reading value: (String) -> Any?) {
        if let keyCode = value(Key.keyCode) as? Int, let modifiers = value(Key.modifiers) as? Int,
           let code = UInt32(exactly: keyCode), code < 128, let raw = UInt8(exactly: modifiers), raw < 16 {
            let combo = KeyCombo(keyCode: code, modifiers: Modifiers(rawValue: raw))
            if ShortcutRules.problem(with: combo) == nil { shortcut = combo }
        }
        filter.showsMinimized = value(Key.minimized) as? Bool ?? filter.showsMinimized
        filter.showsHiddenApps = value(Key.hidden) as? Bool ?? filter.showsHiddenApps
        filter.showsOtherDesktops = value(Key.otherDesktops) as? Bool ?? filter.showsOtherDesktops
        size = (value(Key.size) as? String).flatMap(Size.init) ?? size
        if let delay = value(Key.showDelay) as? Double, let known = Self.showDelays.first(where: { abs($0 - delay) < 0.001 }) {
            showDelay = known
        }
    }

    public var stored: [String: Any] {
        [
            Key.keyCode: Int(shortcut.keyCode), Key.modifiers: Int(shortcut.modifiers.rawValue),
            Key.minimized: filter.showsMinimized, Key.hidden: filter.showsHiddenApps,
            Key.otherDesktops: filter.showsOtherDesktops, Key.size: size.rawValue, Key.showDelay: showDelay,
        ]
    }
}

/// Which of the open windows the switcher offers.
public struct WindowFilter: Equatable, Sendable {
    public var showsMinimized = true
    public var showsHiddenApps = true
    /// Windows on desktops that are not showing, and full-screen windows.
    public var showsOtherDesktops = true

    public init() {}

    public func admits(_ window: WindowSnapshot) -> Bool {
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
        /// macOS uses this combination, or the same one with ⇧, which steps backwards.
        case usedByMacOS(KeyCombo)
        /// ⌘ and a letter, such as ⌘C: nearly every app needs these.
        case everyday
    }

    private static let navigationKeys: Set<UInt32> = [
        KeyCode.escape, KeyCode.leftArrow, KeyCode.rightArrow, KeyCode.upArrow, KeyCode.downArrow,
    ]

    /// - Parameters:
    ///   - actionKeys: the keys that act on windows, in the current keyboard layout.
    ///   - letterKeys: the keys that type letters, in the current keyboard layout.
    ///   - system: the shortcuts macOS uses itself.
    public static func problem(
        with combo: KeyCombo, actionKeys: Set<UInt32> = [], letterKeys: Set<UInt32> = [], system: Set<KeyCombo> = []
    ) -> Problem? {
        if combo.modifiers.isDisjoint(with: [.command, .option, .control]) { return .needsModifier }
        if combo.modifiers.contains(.shift) { return .includesShift }
        if navigationKeys.contains(combo.keyCode) || actionKeys.contains(combo.keyCode) { return .usedInSwitcher }
        // Known for certain, whatever the system's list says.
        if combo == KeyCombo(keyCode: KeyCode.tab, modifiers: .command) { return .usedByMacOS(combo) }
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
