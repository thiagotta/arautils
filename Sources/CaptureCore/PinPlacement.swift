import CoreGraphics

/// Where a pinned capture stands and how it grows, in global points from the top left.
public enum PinPlacement {
    /// Larger than this share of the visible frame in either direction counts as too large to stand
    /// where it was.
    public static let largeShare: CGFloat = 0.8
    /// A pin too large is made to fit this share of the visible frame.
    public static let fitShare: CGFloat = 0.5
    /// How far a pin moves down and right off another one at the same place.
    public static let cascade: CGFloat = 24
    public static let smallest: CGFloat = 0.1
    public static let largest: CGFloat = 4

    /// Over the place it was captured at its size; else scaled to fit half the visible frame and
    /// centred. Moved off pins already at the same place, and kept inside the visible frame.
    public static func frame(captured: CGRect?, size: CGSize, visible: CGRect, existing: [CGRect]) -> CGRect {
        var frame: CGRect
        if let captured, captured.width <= visible.width * largeShare, captured.height <= visible.height * largeShare {
            frame = CGRect(origin: captured.origin, size: size)
        } else {
            let scale = min(1, visible.width * fitShare / size.width, visible.height * fitShare / size.height)
            let fitted = CGSize(width: size.width * scale, height: size.height * scale)
            frame = CGRect(x: visible.midX - fitted.width / 2, y: visible.midY - fitted.height / 2, width: fitted.width, height: fitted.height)
        }
        frame = inside(frame, visible)
        var moves = 0
        while existing.contains(where: { same($0.origin, frame.origin) }), moves < 100 {
            frame = inside(frame.offsetBy(dx: cascade, dy: cascade), visible)
            moves += 1
        }
        return frame
    }

    /// The frame after scaling by `factor` around `point`, between 10 % and 400 % of `size` and never
    /// larger than the visible frame, kept on it.
    public static func resized(_ frame: CGRect, by factor: CGFloat, around point: CGPoint, size: CGSize, visible: CGRect) -> CGRect {
        let current = frame.width / size.width
        let limit = min(largest, visible.width / size.width, visible.height / size.height)
        let scale = min(max(current * factor, smallest), max(limit, smallest))
        let width = size.width * scale, height = size.height * scale
        let ratio = width / frame.width
        let origin = CGPoint(x: point.x - (point.x - frame.minX) * ratio, y: point.y - (point.y - frame.minY) * ratio)
        return inside(CGRect(origin: origin, size: CGSize(width: width, height: height)), visible)
    }

    /// At its own size, keeping its top-left corner.
    public static func actualSize(_ frame: CGRect, size: CGSize, visible: CGRect) -> CGRect {
        inside(CGRect(origin: frame.origin, size: size), visible)
    }

    /// Moved, not shrunk, so that as much of it as possible is on the visible frame.
    static func inside(_ frame: CGRect, _ visible: CGRect) -> CGRect {
        var frame = frame
        if frame.maxX > visible.maxX { frame.origin.x = visible.maxX - frame.width }
        if frame.maxY > visible.maxY { frame.origin.y = visible.maxY - frame.height }
        frame.origin.x = max(frame.minX, visible.minX)
        frame.origin.y = max(frame.minY, visible.minY)
        return frame
    }

    private static func same(_ a: CGPoint, _ b: CGPoint) -> Bool { abs(a.x - b.x) < 1 && abs(a.y - b.y) < 1 }
}
