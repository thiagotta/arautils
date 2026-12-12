import Foundation

/// How a held key repeats, derived from the user's keyboard settings.
///
/// macOS stores "Delay until repeat" and "Key repeat rate" in the global defaults `InitialKeyRepeat`
/// and `KeyRepeat`, both counted in sixtieths of a second. Global shortcuts do not repeat on
/// their own, so AraUtils reproduces the behaviour from these values.
public struct KeyRepeatTiming: Equatable, Sendable {
    /// What macOS uses when the user has never moved the sliders.
    public static let defaultInitialTicks = 25
    public static let defaultRepeatTicks = 6
    /// The "Off" position of the repeat slider is stored as a very large number.
    public static let offThresholdTicks = 600

    /// Time a key is held before it starts repeating.
    public var initialDelay: TimeInterval
    /// Time between repeats.
    public var interval: TimeInterval
    /// False when the user has turned key repeat off.
    public var isEnabled: Bool

    public init(initialKeyRepeat: Int? = nil, keyRepeat: Int? = nil) {
        let initial = Self.valid(initialKeyRepeat) ?? Self.defaultInitialTicks
        let rate = Self.valid(keyRepeat) ?? Self.defaultRepeatTicks
        isEnabled = initial < Self.offThresholdTicks && rate < Self.offThresholdTicks
        initialDelay = Double(initial) / 60
        interval = Double(rate) / 60
    }

    private static func valid(_ ticks: Int?) -> Int? {
        guard let ticks, ticks > 0 else { return nil }
        return ticks
    }
}
