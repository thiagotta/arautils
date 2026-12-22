import CoreGraphics

/// Where a window dragged with ⇧ goes, by where the pointer is on its screen.
public enum DropZones {
    /// The share of a screen's width and height that counts as its edge.
    public static let edge: CGFloat = 0.2

    /// A corner gives a quarter, a side a half, the top the whole usable area; elsewhere nothing.
    public static func placement(at point: CGPoint, on screen: LayoutScreen) -> Placement? {
        let frame = screen.frame
        guard frame.width > 0, frame.height > 0 else { return nil }
        let x = (point.x - frame.minX) / frame.width, y = (point.y - frame.minY) / frame.height
        let side: Side? = x < edge ? .left : x > 1 - edge ? .right : nil
        let row: Row? = y < edge ? .top : y > 1 - edge ? .bottom : nil
        switch (side, row) {
        case (let side?, let row?): return .quarter(row, side)
        case (let side?, nil): return .half(side)
        case (nil, .top?): return .fill
        default: return nil
        }
    }

    /// The zone under the point, on the screen that holds it.
    public static func target(at point: CGPoint, screens: [LayoutScreen]) -> WindowDrag.Target? {
        guard let screen = screens.first(where: { $0.frame.contains(point) }),
              let placement = placement(at: point, on: screen), let frame = placement.frame(in: screen.usable)
        else { return nil }
        return WindowDrag.Target(placement: placement, screen: screen, frame: frame)
    }
}

/// One press of the left button, followed until it is let go: which window it went to, whether
/// that window is being moved, and where it would go.
public struct WindowDrag: Sendable {
    public struct Target: Hashable, Sendable {
        public let placement: Placement
        public let screen: LayoutScreen
        /// In the screen's usable area.
        public let frame: CGRect
    }

    public struct Drop: Hashable, Sendable {
        public let window: UInt32
        public let target: Target
        /// Where the window was when the button went down.
        public let from: CGRect
    }

    /// The window the button went down in.
    public private(set) var window: UInt32?
    /// Its frame then.
    public private(set) var start: CGRect?
    /// Whether the window has moved since: only then is this a window being dragged.
    public private(set) var isMoving = false
    public private(set) var target: Target?

    public init() {}

    /// The button went down; without a window or its frame there is nothing to follow.
    public mutating func pressed(window: UInt32?, frame: CGRect?) {
        self = WindowDrag()
        guard let window, let frame else { return }
        self.window = window
        start = frame
    }

    /// Whether the window's frame should be read: only until it is known to move.
    public var wantsFrame: Bool { window != nil && !isMoving }

    /// The window's frame while the button is down. Moving: its corner moved by 2 points or more
    /// and its size stayed, so it is not being resized.
    public mutating func windowIsAt(_ frame: CGRect) {
        guard let start, !isMoving else { return }
        let moved = hypot(frame.minX - start.minX, frame.minY - start.minY) >= 2
        let sameSize = abs(frame.width - start.width) < 1 && abs(frame.height - start.height) < 1
        isMoving = moved && sameSize
    }

    /// The pointer moved, or ⇧ changed. Returns the target, nil for none.
    @discardableResult
    public mutating func pointer(at point: CGPoint, shift: Bool, screens: [LayoutScreen]) -> Target? {
        target = isMoving && shift ? DropZones.target(at: point, screens: screens) : nil
        return target
    }

    /// The button was let go: the drop, if a target was showing.
    public mutating func released() -> Drop? {
        defer { self = WindowDrag() }
        guard let window, let start, let target else { return nil }
        return Drop(window: window, target: target, from: start)
    }
}
