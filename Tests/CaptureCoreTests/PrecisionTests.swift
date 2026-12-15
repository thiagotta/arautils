import CoreGraphics
import Testing
@testable import CaptureCore

private let retina = DisplaySnapshot(id: 1, frame: CGRect(x: 0, y: 0, width: 1512, height: 982), scale: 2)
private let plain = DisplaySnapshot(id: 2, frame: CGRect(x: 1512, y: 0, width: 1920, height: 1080), scale: 1)

@Suite struct PrecisionTests {
    @Test func squareTakesTheLongerSide() {
        let rect = SelectionGeometry.selection(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 400, y: 220), square: true, centred: false, on: retina)
        #expect(rect == CGRect(x: 100, y: 100, width: 300, height: 300))
        let up = SelectionGeometry.selection(from: CGPoint(x: 400, y: 400), to: CGPoint(x: 300, y: 380), square: true, centred: false, on: retina)
        #expect(up == CGRect(x: 300, y: 300, width: 100, height: 100))
    }

    @Test func squareStopsAtTheNearerEdge() {
        let rect = SelectionGeometry.selection(from: CGPoint(x: 1400, y: 100), to: CGPoint(x: 1700, y: 400), square: true, centred: false, on: retina)
        #expect(rect == CGRect(x: 1400, y: 100, width: 112, height: 112))
    }

    @Test func fromTheCentre() {
        let rect = SelectionGeometry.selection(from: CGPoint(x: 500, y: 500), to: CGPoint(x: 600, y: 550), square: false, centred: true, on: retina)
        #expect(rect == CGRect(x: 400, y: 450, width: 200, height: 100))
        let near = SelectionGeometry.selection(from: CGPoint(x: 30, y: 500), to: CGPoint(x: 130, y: 550), square: false, centred: true, on: retina)
        #expect(near == CGRect(x: 0, y: 450, width: 60, height: 100), "as far as the nearer edge allows")
        let both = SelectionGeometry.selection(from: CGPoint(x: 500, y: 500), to: CGPoint(x: 600, y: 520), square: true, centred: true, on: retina)
        #expect(both == CGRect(x: 400, y: 400, width: 200, height: 200))
    }

    @Test func nudgingMovesByPixelsAndStaysOnTheDisplay() {
        let rect = CGRect(x: 100, y: 100, width: 50, height: 50)
        #expect(SelectionGeometry.nudged(rect, x: 1, y: 0, on: retina) == CGRect(x: 100.5, y: 100, width: 50, height: 50))
        #expect(SelectionGeometry.nudged(rect, x: -10, y: 10, on: plain.offsetFree) == CGRect(x: 90, y: 110, width: 50, height: 50))
        #expect(SelectionGeometry.nudged(CGRect(x: 1, y: 0, width: 50, height: 50), x: -10, y: -10, on: retina).origin == .zero)
    }

    @Test func resizingMovesTheRightAndLowerEdges() {
        let rect = CGRect(x: 100, y: 100, width: 50, height: 50)
        #expect(SelectionGeometry.resized(rect, x: 1, y: -2, on: retina) == CGRect(x: 100, y: 100, width: 50.5, height: 49))
        #expect(SelectionGeometry.resized(rect, x: -1000, y: 0, on: retina).width == SelectionGeometry.minimumSide)
        #expect(SelectionGeometry.resized(rect, x: 10_000, y: 0, on: retina).maxX == 1512)
    }

    @Test func aPointerMovedByKeysSitsInTheMiddleOfAPixel() {
        #expect(SelectionGeometry.pointer(CGPoint(x: 10.3, y: 10.9), movedBy: 1, 0, on: retina) == CGPoint(x: 10.75, y: 10.75))
        #expect(SelectionGeometry.pointer(CGPoint(x: 1520.6, y: 5), movedBy: -10, 0, on: plain) == CGPoint(x: 1512.5, y: 5.5))
        #expect(SelectionGeometry.pointer(CGPoint(x: 1511.9, y: 981.9), movedBy: 5, 5, on: retina) == CGPoint(x: 1511.75, y: 981.75))
        let a = SelectionGeometry.pointer(CGPoint(x: 10, y: 10), movedBy: 0, 0, on: retina)
        let b = SelectionGeometry.pointer(CGPoint(x: 20, y: 20), movedBy: 0, 0, on: retina)
        #expect(SelectionGeometry.selection(from: a, to: b, on: retina) == CGRect(x: 10, y: 10, width: 10.5, height: 10.5), "both pixels are in it")
    }

    @Test func middleHandlesOnlyOnLongSides() {
        #expect(SelectionHandle.handles(of: CGRect(x: 0, y: 0, width: 100, height: 100)).count == 8)
        let narrow = SelectionHandle.handles(of: CGRect(x: 0, y: 0, width: 30, height: 100)).map(\.0)
        #expect(Set(narrow) == [.topLeft, .topRight, .bottomRight, .bottomLeft, .left, .right])
    }

    @Test func theNearestHandleWithinReach() {
        let rect = CGRect(x: 100, y: 100, width: 200, height: 100)
        #expect(SelectionHandle.handle(at: CGPoint(x: 304, y: 203), of: rect) == .bottomRight)
        #expect(SelectionHandle.handle(at: CGPoint(x: 200, y: 97), of: rect) == .top)
        #expect(SelectionHandle.handle(at: CGPoint(x: 200, y: 150), of: rect) == nil)
        #expect(SelectionHandle.handle(at: CGPoint(x: 310, y: 210), of: rect) == nil)
    }

    @Test func draggingHandles() {
        let rect = CGRect(x: 100, y: 100, width: 200, height: 100)
        #expect(SelectionHandle.bottomRight.dragged(rect, to: CGPoint(x: 300, y: 220), square: false, on: retina) == CGRect(x: 100, y: 100, width: 200, height: 120))
        #expect(SelectionHandle.top.dragged(rect, to: CGPoint(x: 999, y: 90), square: false, on: retina) == CGRect(x: 100, y: 90, width: 200, height: 110))
        #expect(SelectionHandle.left.dragged(rect, to: CGPoint(x: 400, y: 0), square: false, on: retina) == CGRect(x: 300, y: 100, width: 100, height: 100), "turned over")
        #expect(SelectionHandle.topLeft.dragged(rect, to: CGPoint(x: 0, y: 50), square: true, on: retina) == CGRect(x: 100, y: 0, width: 200, height: 200), "a square as large as the top edge allows")
        #expect(SelectionHandle.right.dragged(rect, to: CGPoint(x: 101, y: 0), square: false, on: retina).width == SelectionGeometry.minimumSide)
    }

    @Test func aSquareCornerKeepsTheOppositeCorner() {
        let rect = CGRect(x: 100, y: 100, width: 200, height: 100)
        let square = SelectionHandle.bottomRight.dragged(rect, to: CGPoint(x: 400, y: 220), square: true, on: retina)
        #expect(square == CGRect(x: 100, y: 100, width: 300, height: 300))
    }

    @Test func thePreviousAreaOnItsDisplay() {
        let area = PreviousArea(CGRect(x: 1600, y: 100, width: 200, height: 100), on: plain)
        #expect(area.rect == CGRect(x: 88, y: 100, width: 200, height: 100))
        let placed = area.place(on: [retina, plain], pointer: CGPoint(x: 10, y: 10))
        #expect(placed?.0 == CGRect(x: 1600, y: 100, width: 200, height: 100))
        #expect(placed?.1 == plain)
    }

    @Test func thePreviousAreaOnASmallerDisplay() {
        let smaller = DisplaySnapshot(id: 2, frame: CGRect(x: 1512, y: 0, width: 200, height: 150), scale: 1)
        let area = PreviousArea(display: 2, rect: CGRect(x: 100, y: 100, width: 200, height: 100))
        #expect(area.place(on: [smaller], pointer: .zero)?.0 == CGRect(x: 1612, y: 100, width: 100, height: 50))
        let far = PreviousArea(display: 2, rect: CGRect(x: 500, y: 500, width: 20, height: 20))
        #expect(far.place(on: [smaller], pointer: .zero) == nil)
    }

    @Test func thePreviousAreaWhenItsDisplayIsGone() {
        let area = PreviousArea(display: 9, rect: CGRect(x: 100, y: 100, width: 200, height: 100))
        #expect(area.place(on: [retina, plain], pointer: CGPoint(x: 1600, y: 10))?.0 == CGRect(x: 1612, y: 100, width: 200, height: 100))
        let wide = PreviousArea(display: 9, rect: CGRect(x: 1400, y: 100, width: 300, height: 100))
        #expect(wide.place(on: [retina], pointer: CGPoint(x: 10, y: 10)) == nil)
    }

    @Test func thePreviousAreaIsStored() {
        let area = PreviousArea(display: 7, rect: CGRect(x: 10.5, y: -3, width: 200, height: 100))
        #expect(PreviousArea(stored: area.stored) == area)
        for damaged in ["", "1 2 3", "x 1 2 3 4", "-1 0 0 10 10", "1 0 0 2 10", "1 0 0 inf 10", "1.5 0 0 10 10"] {
            #expect(PreviousArea(stored: damaged) == nil, "\(damaged)")
        }
    }
}

private extension DisplaySnapshot {
    /// The same display at the origin, for arithmetic that should not care where it is.
    var offsetFree: DisplaySnapshot { DisplaySnapshot(id: id, frame: CGRect(origin: .zero, size: frame.size), scale: scale) }
}
