import AraCore
import CaptureCore
import SwitcherCore

/// Everything in AraUtils that has a shortcut, whichever utility it belongs to.
enum ShortcutPurpose: Hashable, CaseIterable {
    case allWindows, activeApp, screen, captureArea, captureFullScreen, capturePreviousArea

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
        }
    }
}
