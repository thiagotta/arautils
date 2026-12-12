import CoreGraphics

/// Decides when pointer movement counts as intent.
///
/// The pointer is often resting where the panel appears, and a trackpad picks up stray touches
/// while the user cycles with the keyboard. Hover therefore selects only once the pointer has
/// travelled a real distance from where it was when the panel appeared; after that it stays open
/// until the keyboard moves the selection or tiles move, which starts a new gate.
public struct PointerGate: Equatable, Sendable {
    public static let defaultThreshold: CGFloat = 12

    public let origin: CGPoint
    public let threshold: CGFloat
    public private(set) var isOpen = false

    public init(origin: CGPoint, threshold: CGFloat = PointerGate.defaultThreshold) {
        self.origin = origin
        self.threshold = threshold
    }

    /// Reports whether movement to `point` should be acted on.
    public mutating func admits(_ point: CGPoint) -> Bool {
        if isOpen { return true }
        let dx = point.x - origin.x
        let dy = point.y - origin.y
        if dx * dx + dy * dy >= threshold * threshold { isOpen = true }
        return isOpen
    }
}

/// Tells clicks that help typing from clicks that leave a search.
public enum SearchClicks {
    /// Whether the topmost window at a point floats above ordinary windows.
    /// - Parameter windows: front to back.
    public static func isOverlay(at point: CGPoint, windows: [(frame: CGRect, layer: Int, alpha: Double)]) -> Bool {
        (windows.first { $0.alpha > 0 && $0.frame.contains(point) }?.layer ?? 0) > 0
    }
}
