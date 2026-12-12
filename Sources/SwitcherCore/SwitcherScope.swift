import CoreGraphics

/// Which windows a shortcut is for.
public enum SwitcherScope: String, CaseIterable, Sendable {
    case allWindows, activeApp, screen
}

/// What to do about one app.
public struct AppException: Equatable, Sendable, Identifiable {
    public enum Treatment: String, CaseIterable, Sendable {
        /// Its windows are not listed.
        case hidesWindows
        /// The shortcuts are off while it is in front.
        case turnsShortcutsOff
    }

    public var bundleID: String
    /// Shown when the app is no longer installed.
    public var name: String
    public var treatment: Treatment
    public var id: String { bundleID }

    public init(bundleID: String, name: String, treatment: Treatment = .hidesWindows) {
        self.bundleID = bundleID
        self.name = name
        self.treatment = treatment
    }

    init?(stored: [String: String]) {
        guard let bundleID = stored["app"], !bundleID.isEmpty,
              let treatment = stored["treatment"].flatMap(Treatment.init)
        else { return nil }
        self.init(bundleID: bundleID, name: stored["name"] ?? bundleID, treatment: treatment)
    }

    var stored: [String: String] { ["app": bundleID, "name": name, "treatment": treatment.rawValue] }
}

public enum ScreenGeometry {
    /// The screen that holds most of a window, or the nearest one when none holds any of it.
    /// All rectangles share one coordinate system.
    public static func screen(holding frame: CGRect, among screens: [CGRect]) -> Int? {
        func area(_ screen: CGRect) -> CGFloat {
            let shared = screen.intersection(frame)
            return shared.isNull ? 0 : shared.width * shared.height
        }
        func distance(_ screen: CGRect) -> CGFloat {
            let dx = max(screen.minX - frame.midX, 0, frame.midX - screen.maxX)
            let dy = max(screen.minY - frame.midY, 0, frame.midY - screen.maxY)
            return dx * dx + dy * dy
        }
        guard let best = screens.indices.max(by: { area(screens[$0]) < area(screens[$1]) }) else { return nil }
        return area(screens[best]) > 0 ? best : screens.indices.min { distance(screens[$0]) < distance(screens[$1]) }
    }
}
