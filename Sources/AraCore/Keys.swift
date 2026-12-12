/// Keyboard modifiers, independent of AppKit, Carbon and CoreGraphics representations.
public struct Modifiers: OptionSet, Hashable, Sendable {
    public let rawValue: UInt8
    public init(rawValue: UInt8) { self.rawValue = rawValue }

    public static let command = Modifiers(rawValue: 1 << 0)
    public static let option = Modifiers(rawValue: 1 << 1)
    public static let control = Modifiers(rawValue: 1 << 2)
    public static let shift = Modifiers(rawValue: 1 << 3)

    private static let names: [(Modifiers, symbol: String, name: String)] = [
        (.control, "⌃", "Control"), (.option, "⌥", "Option"), (.shift, "⇧", "Shift"), (.command, "⌘", "Command"),
    ]

    /// The symbols in the order macOS writes them.
    public var symbols: String { Self.names.filter { contains($0.0) }.map(\.symbol).joined() }
    /// The names for assistive technology.
    public var spoken: String { Self.names.filter { contains($0.0) }.map(\.name).joined(separator: " ") }
}

/// Virtual key codes that are the same on every keyboard layout.
public enum KeyCode {
    public static let tab: UInt32 = 48
    public static let escape: UInt32 = 53
    public static let leftArrow: UInt32 = 123
    public static let rightArrow: UInt32 = 124
    public static let downArrow: UInt32 = 125
    public static let upArrow: UInt32 = 126
}

/// A key plus the modifiers that must be held with it.
public struct KeyCombo: Hashable, Sendable {
    public var keyCode: UInt32
    public var modifiers: Modifiers

    public init(keyCode: UInt32, modifiers: Modifiers) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// The same key with extra modifiers held.
    public func adding(_ extra: Modifiers) -> KeyCombo {
        KeyCombo(keyCode: keyCode, modifiers: modifiers.union(extra))
    }
}
