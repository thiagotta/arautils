import CoreGraphics

/// Shaping, nudging and resizing a selection, always in whole pixels of its display.
extension SelectionGeometry {
    /// A drag from `start` to `end`, square and from the centre as asked, that stays on the display.
    /// A square stops at the nearer edge, so that it stays a square.
    public static func selection(
        from start: CGPoint, to end: CGPoint, square: Bool, centred: Bool, on display: DisplaySnapshot
    ) -> CGRect {
        guard square || centred else { return selection(from: start, to: end, on: display) }
        let frame = display.frame
        var dx = end.x - start.x, dy = end.y - start.y
        // How far the selection may reach from the start in the direction it goes.
        var roomX = dx >= 0 ? frame.maxX - start.x : start.x - frame.minX
        var roomY = dy >= 0 ? frame.maxY - start.y : start.y - frame.minY
        if centred {
            roomX = min(start.x - frame.minX, frame.maxX - start.x)
            roomY = min(start.y - frame.minY, frame.maxY - start.y)
        }
        roomX = max(roomX, 0)
        roomY = max(roomY, 0)
        if square {
            let side = min(max(abs(dx), abs(dy)), roomX, roomY)
            dx = dx < 0 ? -side : side
            dy = dy < 0 ? -side : side
        } else {
            dx = dx < 0 ? -min(-dx, roomX) : min(dx, roomX)
            dy = dy < 0 ? -min(-dy, roomY) : min(dy, roomY)
        }
        let from = centred ? CGPoint(x: start.x - dx, y: start.y - dy) : start
        return selection(from: from, to: CGPoint(x: start.x + dx, y: start.y + dy), on: display)
    }

    /// How far a rectangle may move and stay whole on its display: the wanted distance, shortened.
    public static func allowedShift(of rect: CGRect, by delta: CGVector, on display: DisplaySnapshot) -> CGVector {
        let frame = display.frame
        return CGVector(
            dx: min(max(delta.dx, frame.minX - rect.minX), frame.maxX - rect.maxX),
            dy: min(max(delta.dy, frame.minY - rect.minY), frame.maxY - rect.maxY)
        )
    }

    /// Moved by whole pixels, and kept on the display.
    public static func nudged(_ rect: CGRect, x: Int, y: Int, on display: DisplaySnapshot) -> CGRect {
        let wanted = CGVector(dx: CGFloat(x) / display.scale, dy: CGFloat(y) / display.scale)
        let shift = allowedShift(of: rect, by: wanted, on: display)
        return rect.offsetBy(dx: shift.dx, dy: shift.dy)
    }

    /// The right edge moved by `x` pixels and the lower edge by `y`, never shorter than the minimum
    /// and never past the display.
    public static func resized(_ rect: CGRect, x: Int, y: Int, on display: DisplaySnapshot) -> CGRect {
        let frame = display.frame
        let width = min(max(rect.width + CGFloat(x) / display.scale, minimumSide), frame.maxX - rect.minX)
        let height = min(max(rect.height + CGFloat(y) / display.scale, minimumSide), frame.maxY - rect.minY)
        return CGRect(x: rect.minX, y: rect.minY, width: width, height: height)
    }

    /// At least the minimum on each side, grown away from the display's edge where it has to.
    public static func atLeastMinimum(_ rect: CGRect, on display: DisplaySnapshot) -> CGRect {
        var result = rect
        let frame = display.frame
        if result.width < minimumSide {
            result.size.width = minimumSide
            if result.maxX > frame.maxX { result.origin.x = frame.maxX - minimumSide }
        }
        if result.height < minimumSide {
            result.size.height = minimumSide
            if result.maxY > frame.maxY { result.origin.y = frame.maxY - minimumSide }
        }
        return result
    }

    /// The middle of the pixel a point is in, moved by whole pixels and kept on the display. The
    /// middle, so that a selection between two such points has both their pixels in it.
    public static func pointer(_ point: CGPoint, movedBy x: Int, _ y: Int, on display: DisplaySnapshot) -> CGPoint {
        let frame = display.frame, scale = display.scale
        let columns = (frame.width * scale).rounded(), rows = (frame.height * scale).rounded()
        let column = min(max(((point.x - frame.minX) * scale).rounded(.down) + CGFloat(x), 0), columns - 1)
        let row = min(max(((point.y - frame.minY) * scale).rounded(.down) + CGFloat(y), 0), rows - 1)
        return CGPoint(x: frame.minX + (column + 0.5) / scale, y: frame.minY + (row + 0.5) / scale)
    }
}

/// The grips of a selection that is being adjusted.
public enum SelectionHandle: CaseIterable, Hashable, Sendable {
    case topLeft, top, topRight, right, bottomRight, bottom, bottomLeft, left

    /// Sides shorter than this have no handle in their middle.
    public static let middleFrom: CGFloat = 40
    /// How near the pointer has to be.
    public static let reach: CGFloat = 6

    /// Where each handle of a rectangle is.
    public static func handles(of rect: CGRect) -> [(SelectionHandle, CGPoint)] {
        allCases.compactMap { handle in
            switch handle {
            case .top where rect.width < middleFrom, .bottom where rect.width < middleFrom: nil
            case .left where rect.height < middleFrom, .right where rect.height < middleFrom: nil
            default: (handle, handle.point(of: rect))
            }
        }
    }

    /// The handle nearest to a point, if one is within reach.
    public static func handle(at point: CGPoint, of rect: CGRect) -> SelectionHandle? {
        handles(of: rect)
            .map { ($0.0, max(abs($0.1.x - point.x), abs($0.1.y - point.y))) }
            .filter { $0.1 <= reach }
            .min { $0.1 < $1.1 }?.0
    }

    public func point(of rect: CGRect) -> CGPoint {
        let x: CGFloat = switch self {
        case .topLeft, .left, .bottomLeft: rect.minX
        case .top, .bottom: rect.midX
        case .topRight, .right, .bottomRight: rect.maxX
        }
        let y: CGFloat = switch self {
        case .topLeft, .top, .topRight: rect.minY
        case .left, .right: rect.midY
        case .bottomLeft, .bottom, .bottomRight: rect.maxY
        }
        return CGPoint(x: x, y: y)
    }

    private var movesX: Bool { self != .top && self != .bottom }
    private var movesY: Bool { self != .left && self != .right }

    /// The corner across from a corner handle, which stays where it is.
    private var opposite: SelectionHandle {
        switch self {
        case .topLeft: .bottomRight
        case .top: .bottom
        case .topRight: .bottomLeft
        case .right: .left
        case .bottomRight: .topLeft
        case .bottom: .top
        case .bottomLeft: .topRight
        case .left: .right
        }
    }

    /// The rectangle after this handle was dragged from where it was to `point`. Dragged across the
    /// other side, it turns over as a drag would. Square works for the corners.
    public func dragged(_ rect: CGRect, to point: CGPoint, square: Bool, on display: DisplaySnapshot) -> CGRect {
        let fixed = opposite.point(of: rect)
        let result: CGRect
        if movesX && movesY {
            result = SelectionGeometry.selection(from: fixed, to: point, square: square, centred: false, on: display)
        } else {
            // One side moves; the other two stay where they were.
            let from = CGPoint(x: movesX ? fixed.x : rect.minX, y: movesY ? fixed.y : rect.minY)
            let to = CGPoint(x: movesX ? point.x : rect.maxX, y: movesY ? point.y : rect.maxY)
            result = SelectionGeometry.selection(from: from, to: to, on: display)
        }
        return SelectionGeometry.atLeastMinimum(result, on: display)
    }
}

/// The area captured last, kept so that it can be captured again.
public struct PreviousArea: Equatable, Sendable {
    public let display: UInt32
    /// In points from the top left of its display.
    public let rect: CGRect

    public init(display: UInt32, rect: CGRect) {
        self.display = display
        self.rect = rect
    }

    public init(_ rect: CGRect, on display: DisplaySnapshot) {
        self.init(display: display.id, rect: rect.offsetBy(dx: -display.frame.minX, dy: -display.frame.minY))
    }

    /// Where to capture it now: on its own display, or at the same place on the one under the
    /// pointer if it fits there. Nil when neither works.
    public func place(on displays: [DisplaySnapshot], pointer: CGPoint) -> (CGRect, DisplaySnapshot)? {
        func at(_ display: DisplaySnapshot) -> CGRect { rect.offsetBy(dx: display.frame.minX, dy: display.frame.minY) }
        if let own = displays.first(where: { $0.id == display }) {
            let inside = at(own).intersection(own.frame)
            guard !inside.isNull, SelectionGeometry.isLargeEnough(inside) else { return nil }
            return (SelectionGeometry.selection(from: inside.origin, to: CGPoint(x: inside.maxX, y: inside.maxY), on: own), own)
        }
        guard let other = displays.first(where: { $0.contains(pointer) }), other.frame.contains(at(other)) else { return nil }
        return (at(other), other)
    }

    /// "id x y width height", for the settings.
    public var stored: String {
        [Double(display), rect.minX, rect.minY, rect.width, rect.height].map { String(describing: $0) }.joined(separator: " ")
    }

    public init?(stored: String) {
        let parts = stored.split(separator: " ").compactMap { Double($0) }
        guard parts.count == 5, parts[0] >= 0, parts[0] <= Double(UInt32.max), parts[0] == parts[0].rounded(),
              parts[3] >= Double(SelectionGeometry.minimumSide), parts[4] >= Double(SelectionGeometry.minimumSide),
              parts.allSatisfy(\.isFinite)
        else { return nil }
        self.init(display: UInt32(parts[0]), rect: CGRect(x: parts[1], y: parts[2], width: parts[3], height: parts[4]))
    }
}
