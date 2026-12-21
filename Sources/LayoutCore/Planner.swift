import AraCore
import CoreGraphics

/// One press of the layout keys.
public struct LayoutKey: Hashable, Sendable {
    public var arrow: Arrow
    /// With ⇧: to the screen in that direction.
    public var otherScreen: Bool

    public init(_ arrow: Arrow, otherScreen: Bool = false) {
        self.arrow = arrow
        self.otherScreen = otherScreen
    }
}

/// Where a window was before its first arrangement.
public struct RememberedFrame: Hashable, Sendable {
    public var frame: CGRect
    public var screen: UInt32

    public init(frame: CGRect, screen: UInt32) {
        self.frame = frame
        self.screen = screen
    }
}

/// A window as a press finds it.
public struct LayoutSituation: Hashable, Sendable {
    public var frame: CGRect
    public var placement: Placement
    public var screen: LayoutScreen
    public var before: RememberedFrame?

    public init(frame: CGRect, placement: Placement, screen: LayoutScreen, before: RememberedFrame? = nil) {
        self.frame = frame
        self.placement = placement
        self.screen = screen
        self.before = before
    }
}

public enum LayoutOutcome: Hashable, Sendable {
    /// Give the window this frame. `placement` is `.free` when it goes back to before or moves
    /// freely to another screen.
    case arrange(frame: CGRect, placement: Placement, screen: LayoutScreen)
    case minimize
    /// Already there.
    case nothing
    /// Not possible: the alert sound.
    case refuse
}

public enum LayoutPlanner {
    /// What one press does, as in Windows' Win + arrow keys. See ux.md for the table.
    public static func step(_ key: LayoutKey, from situation: LayoutSituation, screens: [LayoutScreen]) -> LayoutOutcome {
        if key.otherScreen { return move(situation, toward: key.arrow, screens: screens) }
        let here = situation.screen
        func place(_ placement: Placement, on screen: LayoutScreen? = nil) -> LayoutOutcome {
            let screen = screen ?? here
            guard let frame = placement.frame(in: screen.usable) else { return .refuse }
            return .arrange(frame: frame, placement: placement, screen: screen)
        }
        func travel(_ side: Side) -> LayoutScreen { next(after: here, toward: side, among: screens) }

        switch (situation.placement, key.arrow) {
        case (.free, .left), (.fill, .left): return place(.half(.left))
        case (.free, .right), (.fill, .right): return place(.half(.right))
        case (.free, .up): return place(.fill)
        case (.fill, .up): return .nothing
        case (.free, .down): return .minimize
        case (.fill, .down): return restore(situation, screens: screens)

        case (.half(let side), .left), (.half(let side), .right):
            let toward: Side = key.arrow == .left ? .left : .right
            return side == toward ? place(.half(side.opposite), on: travel(toward)) : restore(situation, screens: screens)
        case (.half(let side), .up): return place(.quarter(.top, side))
        case (.half(let side), .down): return place(.quarter(.bottom, side))

        case (.quarter(let row, let side), .left), (.quarter(let row, let side), .right):
            let toward: Side = key.arrow == .left ? .left : .right
            return side == toward
                ? place(.quarter(row, side.opposite), on: travel(toward))
                : place(.quarter(row, side.opposite))
        case (.quarter(.top, _), .up): return place(.fill)
        case (.quarter(.top, let side), .down), (.quarter(.bottom, let side), .up): return place(.half(side))
        case (.quarter(.bottom, _), .down): return .minimize
        }
    }

    /// The next screen in a row of all screens from left to right, coming back round after the
    /// last one.
    public static func next(after screen: LayoutScreen, toward side: Side, among screens: [LayoutScreen]) -> LayoutScreen {
        let row = screens.sorted { ($0.frame.midX, $0.frame.midY) < ($1.frame.midX, $1.frame.midY) }
        guard let index = row.firstIndex(of: screen) else { return screen }
        let step = side == .left ? -1 : 1
        return row[(index + step + row.count) % row.count]
    }

    /// The nearest screen in a direction, preferring those beside the screen on the other axis.
    public static func neighbour(of screen: LayoutScreen, toward arrow: Arrow, among screens: [LayoutScreen]) -> LayoutScreen? {
        let from = screen.frame
        let candidates = screens.filter { other in
            guard other != screen else { return false }
            return switch arrow {
            case .left: other.frame.midX < from.midX && other.frame.maxX <= from.midX
            case .right: other.frame.midX > from.midX && other.frame.minX >= from.midX
            case .up: other.frame.midY < from.midY && other.frame.maxY <= from.midY
            case .down: other.frame.midY > from.midY && other.frame.minY >= from.midY
            }
        }
        func overlaps(_ other: LayoutScreen) -> Bool {
            switch arrow {
            case .left, .right: other.frame.minY < from.maxY && other.frame.maxY > from.minY
            case .up, .down: other.frame.minX < from.maxX && other.frame.maxX > from.minX
            }
        }
        func distance(_ other: LayoutScreen) -> CGFloat {
            hypot(other.frame.midX - from.midX, other.frame.midY - from.midY)
        }
        return candidates.min { (overlaps($0) ? 0 : 1, distance($0)) < (overlaps($1) ? 0 : 1, distance($1)) }
    }

    private static func move(_ situation: LayoutSituation, toward arrow: Arrow, screens: [LayoutScreen]) -> LayoutOutcome {
        guard let target = neighbour(of: situation.screen, toward: arrow, among: screens) else { return .refuse }
        if let frame = situation.placement.frame(in: target.usable) {
            return .arrange(frame: frame, placement: situation.placement, screen: target)
        }
        // A free window keeps its relative place and size.
        let from = situation.screen.usable, to = target.usable
        let relative = CGRect(
            x: (situation.frame.minX - from.minX) / from.width, y: (situation.frame.minY - from.minY) / from.height,
            width: situation.frame.width / from.width, height: situation.frame.height / from.height
        )
        let frame = CGRect(
            x: to.minX + relative.minX * to.width, y: to.minY + relative.minY * to.height,
            width: relative.width * to.width, height: relative.height * to.height
        )
        return .arrange(frame: LayoutGeometry.clamp(frame, into: to), placement: .free, screen: target)
    }

    /// Back to the frame from before, at the same relative place on the screen the window is on
    /// now; without one, centred at two thirds of the usable area.
    public static func restore(_ situation: LayoutSituation, screens: [LayoutScreen]) -> LayoutOutcome {
        let here = situation.screen
        let usable = here.usable
        guard let before = situation.before else {
            let size = CGSize(width: (usable.width * 2 / 3).rounded(), height: (usable.height * 2 / 3).rounded())
            let frame = CGRect(x: usable.midX - size.width / 2, y: usable.midY - size.height / 2, width: size.width, height: size.height)
            return .arrange(frame: LayoutGeometry.clamp(frame, into: usable), placement: .free, screen: here)
        }
        guard before.screen != here.id, let then = screens.first(where: { $0.id == before.screen }) else {
            return .arrange(frame: LayoutGeometry.clamp(before.frame, into: usable), placement: .free, screen: here)
        }
        let size = CGSize(width: min(before.frame.width, usable.width), height: min(before.frame.height, usable.height))
        let centre = CGPoint(
            x: usable.minX + (before.frame.midX - then.usable.minX) / then.usable.width * usable.width,
            y: usable.minY + (before.frame.midY - then.usable.minY) / then.usable.height * usable.height
        )
        let frame = CGRect(x: centre.x - size.width / 2, y: centre.y - size.height / 2, width: size.width, height: size.height)
        return .arrange(frame: LayoutGeometry.clamp(frame, into: usable), placement: .free, screen: here)
    }
}
