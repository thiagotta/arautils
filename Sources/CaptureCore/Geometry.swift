import CoreGraphics

/// A display as it was when a capture started.
///
/// All of the core counts in points from the top left of the first display, as macOS does for
/// windows and captures. Displays to the left of it or above it have negative coordinates.
public struct DisplaySnapshot: Hashable, Sendable {
    public let id: UInt32
    public let frame: CGRect
    /// Pixels per point.
    public let scale: CGFloat

    public init(id: UInt32, frame: CGRect, scale: CGFloat) {
        self.id = id
        self.frame = frame
        self.scale = scale
    }

    /// Whether a point is on this display. Displays that touch share no point.
    public func contains(_ point: CGPoint) -> Bool { frame.contains(point) }
}

/// What a display showed at one moment.
public struct FrozenDisplay: Sendable {
    public let display: DisplaySnapshot
    public let image: CGImage

    public init(display: DisplaySnapshot, image: CGImage) {
        self.display = display
        self.image = image
    }
}

/// From where the pointer went to what is captured.
public enum SelectionGeometry {
    /// The shortest side in points that counts as a selection and not as a click.
    public static let minimumSide: CGFloat = 4

    /// The area between two points, in any direction, on whole pixels of the display it began on.
    /// It grows to the pixels the pointer touches and never leaves the display.
    public static func selection(from start: CGPoint, to end: CGPoint, on display: DisplaySnapshot) -> CGRect {
        let frame = display.frame
        func x(_ value: CGFloat) -> CGFloat { min(max(value, frame.minX), frame.maxX) }
        func y(_ value: CGFloat) -> CGFloat { min(max(value, frame.minY), frame.maxY) }
        let rect = CGRect(
            x: min(x(start.x), x(end.x)), y: min(y(start.y), y(end.y)),
            width: abs(x(start.x) - x(end.x)), height: abs(y(start.y) - y(end.y))
        )
        return points(pixels(of: rect, on: display), on: display)
    }

    public static func isLargeEnough(_ selection: CGRect) -> Bool {
        selection.width >= minimumSide && selection.height >= minimumSide
    }

    /// The whole pixels of the display's picture that a rectangle touches, for cutting it out.
    /// Empty when the rectangle is not on the display.
    public static func pixels(of rect: CGRect, on display: DisplaySnapshot) -> CGRect {
        let inside = rect.intersection(display.frame)
        guard !inside.isNull else { return .zero }
        // Positions are sums of fractions; a thousandth of a pixel too much must not add a pixel.
        let slack: CGFloat = 0.001
        let left = ((inside.minX - display.frame.minX) * display.scale + slack).rounded(.down)
        let top = ((inside.minY - display.frame.minY) * display.scale + slack).rounded(.down)
        let right = ((inside.maxX - display.frame.minX) * display.scale - slack).rounded(.up)
        let bottom = ((inside.maxY - display.frame.minY) * display.scale - slack).rounded(.up)
        return CGRect(x: left, y: top, width: max(0, right - left), height: max(0, bottom - top))
    }

    private static func points(_ pixels: CGRect, on display: DisplaySnapshot) -> CGRect {
        CGRect(
            x: display.frame.minX + pixels.minX / display.scale, y: display.frame.minY + pixels.minY / display.scale,
            width: pixels.width / display.scale, height: pixels.height / display.scale
        )
    }
}
