import AraCore

/// What the user can adjust about arranging windows with the keyboard.
///
/// Reads and writes plain property-list values; whatever is missing or makes no sense becomes the
/// default.
public struct LayoutSettings: Equatable, Sendable {
    public static let defaultModifiers: Modifiers = [.control, .option]

    /// Held with an arrow key; nil when the layout keys are off.
    public var modifiers: Modifiers? = LayoutSettings.defaultModifiers
    /// Whether dragging a window with ⇧ shows where it can go.
    public var dropZones = true

    public init() {}

    private enum Key {
        static let modifiers = "layout.modifiers"
        static let isOn = "layout.on"
        static let dropZones = "layout.dropZones"
    }

    public init(reading value: (String) -> Any?) {
        if value(Key.isOn) as? Bool == false {
            modifiers = nil
        } else if let raw = value(Key.modifiers) as? Int, let byte = UInt8(exactly: raw), byte < 16 {
            let stored = Modifiers(rawValue: byte)
            if Self.basicProblem(with: stored) == nil { modifiers = stored }
        }
        if let dropZones = value(Key.dropZones) as? Bool { self.dropZones = dropZones }
    }

    public var stored: [String: Any] {
        var values: [String: Any] = [Key.isOn: modifiers != nil, Key.dropZones: dropZones]
        if let modifiers { values[Key.modifiers] = Int(modifiers.rawValue) }
        return values
    }

    /// The eight key combinations: each arrow, with and without ⇧.
    public static func combos(for modifiers: Modifiers) -> [KeyCombo] {
        Arrow.allCases.flatMap { arrow in
            [KeyCombo(keyCode: arrow.keyCode, modifiers: modifiers), KeyCombo(keyCode: arrow.keyCode, modifiers: modifiers.union(.shift))]
        }
    }

    /// The press a combination stands for, if it is one of the layout keys of `modifiers`.
    public static func key(for combo: KeyCombo, modifiers: Modifiers) -> LayoutKey? {
        guard let arrow = Arrow(keyCode: combo.keyCode) else { return nil }
        if combo.modifiers == modifiers { return LayoutKey(arrow) }
        if combo.modifiers == modifiers.union(.shift) { return LayoutKey(arrow, otherScreen: true) }
        return nil
    }

    public enum Problem: Equatable, Sendable {
        /// With one modifier, arrows move the text cursor or switch desktops.
        case needsTwoModifiers
        /// ⇧ moves windows to another screen.
        case includesShift
        /// A switcher shortcut holds these modifiers, and the switcher moves between rows with
        /// them and the arrows.
        case usedBySwitcher(Modifiers)
        /// Another shortcut of AraUtils is one of the combinations.
        case usedByAraUtils(KeyCombo)
        /// macOS uses one of the combinations and cannot give it up.
        case usedByMacOS(KeyCombo)
    }

    private static func basicProblem(with modifiers: Modifiers) -> Problem? {
        if modifiers.contains(.shift) { return .includesShift }
        if modifiers.intersection([.command, .option, .control]).count < 2 { return .needsTwoModifiers }
        return nil
    }

    /// - Parameters:
    ///   - switcherModifiers: the modifiers of each switcher shortcut.
    ///   - others: AraUtils' other shortcuts.
    ///   - system: the shortcuts macOS uses itself and cannot give up.
    public static func problem(
        with modifiers: Modifiers, switcherModifiers: [Modifiers] = [], others: Set<KeyCombo> = [], system: Set<KeyCombo> = []
    ) -> Problem? {
        if let problem = basicProblem(with: modifiers) { return problem }
        if let held = switcherModifiers.first(where: { modifiers.isSubset(of: $0) }) { return .usedBySwitcher(held) }
        let combos = combos(for: modifiers)
        if let used = combos.first(where: others.contains) { return .usedByAraUtils(used) }
        if let used = combos.first(where: system.contains) { return .usedByMacOS(used) }
        return nil
    }
}

extension Modifiers {
    /// How many modifiers are in the set.
    var count: Int { [Modifiers.command, .option, .control, .shift].filter(contains).count }
}
