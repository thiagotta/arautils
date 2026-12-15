import CoreGraphics

/// A window on the screen when a capture started.
public struct ScreenWindow: Hashable, Sendable {
    public let id: UInt32
    public let frame: CGRect
    /// 0 for ordinary windows. The desktop lies below, menus and the Dock above.
    public let level: Int
    public let alpha: Double

    public init(id: UInt32, frame: CGRect, level: Int = 0, alpha: Double = 1) {
        self.id = id
        self.frame = frame
        self.level = level
        self.alpha = alpha
    }
}

/// Which windows can be captured, and which one is meant.
public enum WindowChoice {
    /// Smaller ones are helpers of their apps that nobody sees as a window.
    static let minimumSide: CGFloat = 32

    /// Keeps the order, which is front to back.
    public static func candidates(_ windows: [ScreenWindow]) -> [ScreenWindow] {
        windows.filter {
            $0.level == 0 && $0.alpha > 0.01 && $0.frame.width >= minimumSide && $0.frame.height >= minimumSide
        }
    }

    /// The frontmost of these windows at a point.
    public static func window(at point: CGPoint, in candidates: [ScreenWindow]) -> ScreenWindow? {
        candidates.first { $0.frame.contains(point) }
    }
}
