import AraCore
import Carbon.HIToolbox

/// How keys are written and spoken.
@MainActor
public enum KeyNames {
    static let functionKeys: [UInt32: Int] = [
        122: 1, 120: 2, 99: 3, 118: 4, 96: 5, 97: 6, 98: 7, 100: 8, 101: 9, 109: 10, 103: 11, 111: 12,
        105: 13, 107: 14, 113: 15, 106: 16, 64: 17, 79: 18, 80: 19, 90: 20,
    ]

    private static let special: [Int: (symbol: String, name: String)] = [
        kVK_Tab: ("⇥", "Tab"), kVK_Space: ("Space", "Space"), kVK_Return: ("↩", "Return"),
        kVK_ANSI_KeypadEnter: ("⌤", "Enter"), kVK_Delete: ("⌫", "Delete"), kVK_ForwardDelete: ("⌦", "Forward Delete"),
        kVK_Escape: ("⎋", "Escape"), kVK_Home: ("↖", "Home"), kVK_End: ("↘", "End"),
        kVK_PageUp: ("⇞", "Page Up"), kVK_PageDown: ("⇟", "Page Down"), kVK_Help: ("Help", "Help"),
        kVK_LeftArrow: ("←", "Left Arrow"), kVK_RightArrow: ("→", "Right Arrow"),
        kVK_UpArrow: ("↑", "Up Arrow"), kVK_DownArrow: ("↓", "Down Arrow"),
    ]

    public static func symbol(_ keyCode: UInt32) -> String {
        special[Int(keyCode)]?.symbol ?? functionKeys[keyCode].map { "F\($0)" }
            ?? KeyboardLayout.character(for: keyCode) ?? "Key \(keyCode)"
    }

    public static func spoken(_ keyCode: UInt32) -> String { special[Int(keyCode)]?.name ?? symbol(keyCode) }
}

@MainActor
extension KeyCombo {
    /// For example "⌥⇥".
    public var display: String { modifiers.symbols + KeyNames.symbol(keyCode) }
    /// For example "Option Tab".
    public var spoken: String { modifiers.spoken + " " + KeyNames.spoken(keyCode) }
}
