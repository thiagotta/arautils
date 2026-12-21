import CoreGraphics

/// A display, in global coordinates with the origin at the top left of the primary display and y
/// growing downwards, as Accessibility and the WindowServer use them.
public struct LayoutScreen: Hashable, Sendable {
    public let id: UInt32
    /// The whole display.
    public let frame: CGRect
    /// Without the menu bar and the Dock.
    public let usable: CGRect

    public init(id: UInt32, frame: CGRect, usable: CGRect) {
        self.id = id
        self.frame = frame
        self.usable = usable
    }
}

public enum Side: Hashable, Sendable {
    case left, right
    public var opposite: Side { self == .left ? .right : .left }
}

public enum Row: Hashable, Sendable {
    case top, bottom
}

/// Where a window is on its screen.
public enum Placement: Hashable, Sendable {
    /// Anywhere, any size.
    case free
    case half(Side)
    case quarter(Row, Side)
    /// The whole usable area.
    case fill

    /// Every placement that has a frame of its own.
    public static let arranged: [Placement] = [
        .fill, .half(.left), .half(.right),
        .quarter(.top, .left), .quarter(.top, .right), .quarter(.bottom, .left), .quarter(.bottom, .right),
    ]

    /// The frame this placement takes in a usable area; nil for a free window.
    public func frame(in usable: CGRect) -> CGRect? {
        // Whole points; the left column and the top row take the extra point, so the two halves
        // always meet exactly.
        let minX = usable.minX.rounded(), maxX = usable.maxX.rounded()
        let minY = usable.minY.rounded(), maxY = usable.maxY.rounded()
        let midX = minX + ((maxX - minX) / 2).rounded(.up)
        let midY = minY + ((maxY - minY) / 2).rounded(.up)
        func columns(_ side: Side) -> (CGFloat, CGFloat) { side == .left ? (minX, midX) : (midX, maxX) }
        func rows(_ row: Row) -> (CGFloat, CGFloat) { row == .top ? (minY, midY) : (midY, maxY) }
        func rect(_ x: (CGFloat, CGFloat), _ y: (CGFloat, CGFloat)) -> CGRect {
            CGRect(x: x.0, y: y.0, width: x.1 - x.0, height: y.1 - y.0)
        }
        switch self {
        case .free: return nil
        case .fill: return rect((minX, maxX), (minY, maxY))
        case .half(let side): return rect(columns(side), (minY, maxY))
        case .quarter(let row, let side): return rect(columns(side), rows(row))
        }
    }

    var side: Side? {
        switch self {
        case .half(let side), .quarter(_, let side): side
        case .free, .fill: nil
        }
    }

    var row: Row? {
        if case .quarter(let row, _) = self { row } else { nil }
    }
}

public enum LayoutGeometry {
    /// Puts a window of `size` against the outer edges of `target`, centred on any axis without
    /// one, and keeps it inside `usable` where it fits.
    public static func align(size: CGSize, target: CGRect, placement: Placement, usable: CGRect) -> CGRect {
        var x: CGFloat = switch placement.side {
        case .left: target.minX
        case .right: target.maxX - size.width
        case nil: target.midX - size.width / 2
        }
        var y: CGFloat = switch placement.row {
        case .top: target.minY
        case .bottom: target.maxY - size.height
        case nil: target.midY - size.height / 2
        }
        if size.width <= usable.width {
            x = min(max(x, usable.minX), usable.maxX - size.width)
        } else {
            // Too wide for the screen: at least the outer edge stays on it.
            x = placement.side == .right ? usable.maxX - size.width : usable.minX
        }
        if size.height <= usable.height {
            y = min(max(y, usable.minY), usable.maxY - size.height)
        } else {
            y = placement.row == .bottom ? usable.maxY - size.height : usable.minY
        }
        return CGRect(origin: CGPoint(x: x.rounded(), y: y.rounded()), size: size)
    }

    /// The frame made no larger than `area` and moved inside it.
    public static func clamp(_ frame: CGRect, into area: CGRect) -> CGRect {
        let size = CGSize(width: min(frame.width, area.width), height: min(frame.height, area.height))
        let x = min(max(frame.minX, area.minX), area.maxX - size.width)
        let y = min(max(frame.minY, area.minY), area.maxY - size.height)
        return CGRect(x: x.rounded(), y: y.rounded(), width: size.width.rounded(), height: size.height.rounded())
    }

    /// Whether two frames are the same, give or take `tolerance` on every edge.
    public static func matches(_ a: CGRect, _ b: CGRect, tolerance: CGFloat = 2) -> Bool {
        abs(a.minX - b.minX) <= tolerance && abs(a.minY - b.minY) <= tolerance
            && abs(a.maxX - b.maxX) <= tolerance && abs(a.maxY - b.maxY) <= tolerance
    }

    /// The screen a window is on: the one holding its centre, else the one it overlaps most, else
    /// the nearest.
    public static func screen(of frame: CGRect, among screens: [LayoutScreen]) -> LayoutScreen? {
        let centre = CGPoint(x: frame.midX, y: frame.midY)
        if let holding = screens.first(where: { $0.frame.contains(centre) }) { return holding }
        func overlap(_ screen: LayoutScreen) -> CGFloat {
            let common = screen.frame.intersection(frame)
            return common.isNull ? 0 : common.width * common.height
        }
        if let most = screens.max(by: { overlap($0) < overlap($1) }), overlap(most) > 0 { return most }
        func distance(_ screen: LayoutScreen) -> CGFloat {
            hypot(screen.frame.midX - centre.x, screen.frame.midY - centre.y)
        }
        return screens.min { distance($0) < distance($1) }
    }
}
