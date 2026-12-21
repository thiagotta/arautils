import AraCore
import CaptureCore
import LayoutCore
import SwitcherCore

/// Everything in AraUtils that has a shortcut, whichever utility it belongs to.
enum ShortcutPurpose: Hashable, CaseIterable {
    case allWindows, activeApp, screen, captureArea, captureFullScreen, capturePreviousArea
    /// The modifiers held with the arrow keys to arrange windows; recorded with any arrow.
    case layout, captureText

    init(_ scope: SwitcherScope) {
        self = switch scope {
        case .allWindows: .allWindows
        case .activeApp: .activeApp
        case .screen: .screen
        }
    }

    init(_ kind: CaptureKind) {
        self = switch kind {
        case .area: .captureArea
        case .fullScreen: .captureFullScreen
        case .previousArea: .capturePreviousArea
        case .text: .captureText
        }
    }

    /// Set for the shortcuts of the window switcher.
    var scope: SwitcherScope? { SwitcherScope.allCases.first { ShortcutPurpose($0) == self } }
    /// Set for those that capture the screen.
    var capture: CaptureKind? { CaptureKind.allCases.first { ShortcutPurpose($0) == self } }

    /// In the middle of a sentence, after "for".
    var phrase: String {
        switch self {
        case .allWindows, .activeApp, .screen: scope?.phrase ?? ""
        case .captureArea: "capturing an area"
        case .captureFullScreen: "capturing the full screen"
        case .capturePreviousArea: "capturing the previous area"
        case .layout: "arranging windows"
        case .captureText: "capturing text"
        }
    }
}

extension LayoutSettings {
    /// How the layout keys are kept among the other shortcuts: the modifiers with ←.
    static func combo(for modifiers: Modifiers) -> KeyCombo { KeyCombo(keyCode: KeyCode.leftArrow, modifiers: modifiers) }
}

extension Modifiers {
    /// "⌃⌥ Arrows".
    var arrowsDisplay: String { symbols + " Arrows" }
}
