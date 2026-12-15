import CoreGraphics
import Testing
@testable import CaptureCore

private let first = DisplaySnapshot(id: 1, frame: CGRect(x: 0, y: 0, width: 1000, height: 800), scale: 2)
private let second = DisplaySnapshot(id: 2, frame: CGRect(x: 1000, y: 0, width: 1000, height: 800), scale: 1)
private let window = ScreenWindow(id: 9, frame: CGRect(x: 100, y: 100, width: 300, height: 200))
private func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
private func focus(_ x: CGFloat, _ y: CGFloat, _ display: UInt32 = 1) -> CaptureMachine.Effect { .magnifier(MagnifierFocus(point: at(x, y), display: display)) }

@Suite struct PrecisionMachineTests {
    private func choosing(_ options: CaptureOptions = CaptureOptions(), pointer: CGPoint = at(5, 5)) -> CaptureMachine {
        var machine = CaptureMachine()
        _ = machine.handle(.trigger(.area, displays: [first, second], pointer: pointer, options: options))
        _ = machine.handle(.frozen(session: 1, windows: [window]))
        return machine
    }

    private func adjusting(_ rect: CGRect = CGRect(x: 100, y: 100, width: 200, height: 100), magnifier: Bool = false) -> CaptureMachine {
        var machine = choosing(CaptureOptions(showsMagnifier: magnifier, adjusts: true))
        _ = machine.handle(.pointerDown(rect.origin, display: 1))
        _ = machine.handle(.pointerUp(at(rect.maxX, rect.maxY)))
        return machine
    }

    // MARK: Magnifier

    @Test func theMagnifierFollowsThePointerWhileAnAreaIsChosen() {
        var machine = CaptureMachine()
        _ = machine.handle(.trigger(.area, displays: [first, second], pointer: at(5, 5), options: CaptureOptions(showsMagnifier: true)))
        #expect(machine.handle(.frozen(session: 1, windows: [window])) == [.showPictures, focus(5, 5)])
        #expect(machine.handle(.pointerMoved(at(1500, 10))) == [focus(1500, 10, 2)])
        _ = machine.handle(.pointerDown(at(1500, 10), display: 2))
        #expect(machine.handle(.pointerMoved(at(1600, 90))).last == focus(1600, 90, 2))
    }

    @Test func theMagnifierIsNotThereForWindows() {
        var machine = choosing(CaptureOptions(showsMagnifier: true))
        #expect(machine.handle(.space) == [.setMode(.window), .highlight(nil), .magnifier(nil)])
        #expect(machine.handle(.pointerMoved(at(150, 150))) == [.highlight(.window(window.frame, display: 1))])
        #expect(machine.handle(.space) == [.setMode(.area), .highlight(nil), focus(150, 150)])
    }

    // MARK: While dragging

    @Test func spaceMovesTheSelection() {
        var machine = choosing()
        _ = machine.handle(.pointerDown(at(100, 100), display: 1))
        _ = machine.handle(.pointerMoved(at(300, 200)))
        _ = machine.handle(.space)
        #expect(machine.handle(.pointerMoved(at(350, 200))) == [.highlight(.area(CGRect(x: 150, y: 100, width: 200, height: 100), display: 1))])
        _ = machine.handle(.spaceUp)
        #expect(machine.handle(.pointerMoved(at(400, 250))) == [.highlight(.area(CGRect(x: 150, y: 100, width: 250, height: 150), display: 1))])
    }

    @Test func aMovedSelectionStaysOnItsDisplay() {
        var machine = choosing()
        _ = machine.handle(.pointerDown(at(100, 100), display: 1))
        _ = machine.handle(.pointerMoved(at(300, 200)))
        _ = machine.handle(.space)
        #expect(machine.handle(.pointerMoved(at(5000, 200))) == [.highlight(.area(CGRect(x: 800, y: 100, width: 200, height: 100), display: 1))])
        #expect(machine.handle(.pointerUp(at(5000, 200))).last == .deliver(.area(CGRect(x: 800, y: 100, width: 200, height: 100), on: first)))
    }

    @Test func shiftMakesASquareAndOptionGrowsFromTheCentre() {
        var machine = choosing()
        _ = machine.handle(.pointerDown(at(500, 400), display: 1))
        _ = machine.handle(.pointerMoved(at(600, 450)))
        #expect(machine.handle(.modifiers(square: true, centred: false)) == [.highlight(.area(CGRect(x: 500, y: 400, width: 100, height: 100), display: 1))])
        #expect(machine.handle(.modifiers(square: false, centred: true)) == [.highlight(.area(CGRect(x: 400, y: 350, width: 200, height: 100), display: 1))])
        #expect(machine.handle(.modifiers(square: false, centred: true)) == [], "nothing changed")
        #expect(machine.handle(.modifiers(square: false, centred: false)) == [.highlight(.area(CGRect(x: 500, y: 400, width: 100, height: 50), display: 1))])
    }

    @Test func modifiersHeldBeforeTheButtonCount() {
        var machine = choosing()
        _ = machine.handle(.modifiers(square: true, centred: false))
        _ = machine.handle(.pointerDown(at(100, 100), display: 1))
        #expect(machine.handle(.pointerMoved(at(200, 130))) == [.highlight(.area(CGRect(x: 100, y: 100, width: 100, height: 100), display: 1))])
    }

    // MARK: Keyboard

    @Test func arrowsMoveThePointerByPixels() {
        var machine = choosing(pointer: at(10, 10))
        #expect(machine.handle(.arrow(ArrowKey(dx: 1, dy: 0))) == [.movePointer(at(10.75, 10.25))])
        #expect(machine.handle(.arrow(ArrowKey(dx: 0, dy: -1, large: true))) == [.movePointer(at(10.75, 5.25))])
        #expect(machine.handle(.arrow(ArrowKey(dx: -100, dy: -100, large: true))) == [.movePointer(at(0.25, 0.25))], "the edge stops it")
    }

    @Test func returnMarksBothCorners() {
        var machine = choosing(pointer: at(10, 10))
        #expect(machine.handle(.confirm) == [])
        _ = machine.handle(.arrow(ArrowKey(dx: 10, dy: 10, large: true)))
        #expect(machine.handle(.pointerUp(at(60, 60))) == [], "the button does not end a selection begun by Return")
        let ended = machine.handle(.confirm)
        #expect(ended == [.hide, .deliver(.area(CGRect(x: 10, y: 10, width: 50.5, height: 50.5), on: first))])
    }

    @Test func returnCapturesTheWindowUnderThePointer() {
        var machine = choosing(pointer: at(150, 150))
        _ = machine.handle(.space)
        #expect(machine.handle(.confirm) == [.hide, .deliver(.window(window, on: first))])
        var nothing = choosing(pointer: at(900, 700))
        _ = nothing.handle(.space)
        #expect(nothing.handle(.confirm) == [] && nothing.isChoosing)
    }

    // MARK: Adjusting

    @Test func releasingKeepsTheSelectionWhenAdjusting() {
        var machine = choosing(CaptureOptions(showsMagnifier: true, adjusts: true))
        _ = machine.handle(.pointerDown(at(100, 100), display: 1))
        _ = machine.handle(.pointerMoved(at(300, 200)))
        let rect = CGRect(x: 100, y: 100, width: 200, height: 100)
        #expect(machine.handle(.pointerUp(at(300, 200))) == [.setMode(.adjust), .highlight(.adjusting(rect, display: 1)), .magnifier(nil)])
        #expect(machine.isChoosing)
        #expect(machine.handle(.space) == [], "Space does nothing here")
        #expect(machine.handle(.confirm) == [.hide, .deliver(.area(rect, on: first))])
    }

    @Test func arrowsNudgeAndOptionArrowsResize() {
        var machine = adjusting()
        #expect(machine.handle(.arrow(ArrowKey(dx: -1, dy: 0))) == [.highlight(.adjusting(CGRect(x: 99.5, y: 100, width: 200, height: 100), display: 1))])
        #expect(machine.handle(.arrow(ArrowKey(dx: 1, dy: 0, edge: true))) == [.highlight(.adjusting(CGRect(x: 99.5, y: 100, width: 200.5, height: 100), display: 1))])
        #expect(machine.handle(.arrow(ArrowKey(dx: 0, dy: 1, large: true, edge: true))) == [.highlight(.adjusting(CGRect(x: 99.5, y: 100, width: 200.5, height: 105), display: 1))])
    }

    @Test func handlesResizeAndTheInsideMoves() {
        var machine = adjusting(magnifier: true)
        #expect(machine.handle(.pointerDown(at(301, 201), display: 1)) == [focus(301, 201)])
        #expect(machine.handle(.pointerMoved(at(300, 220))) == [.highlight(.adjusting(CGRect(x: 100, y: 100, width: 200, height: 120), display: 1)), focus(300, 220)])
        #expect(machine.handle(.pointerUp(at(300, 220))) == [.magnifier(nil)])
        #expect(machine.handle(.pointerDown(at(150, 150), display: 1)) == [], "inside: no magnifier for moving")
        #expect(machine.handle(.pointerMoved(at(160.3, 140))) == [.highlight(.adjusting(CGRect(x: 110.5, y: 90, width: 200, height: 120), display: 1))])
        #expect(machine.handle(.pointerUp(at(160.3, 140))) == [])
    }

    @Test func draggingOutsideStartsAgain() {
        var machine = adjusting()
        #expect(machine.handle(.pointerDown(at(600, 600), display: 1)) == [.setMode(.area), .highlight(nil)])
        _ = machine.handle(.pointerMoved(at(700, 650)))
        #expect(machine.handle(.pointerUp(at(700, 650))).first == .setMode(.adjust))
    }

    @Test func aDoubleClickInsideCaptures() {
        var machine = adjusting()
        #expect(machine.handle(.doubleClick(at(900, 700))) == [])
        #expect(machine.handle(.doubleClick(at(150, 150))) == [.hide, .deliver(.area(CGRect(x: 100, y: 100, width: 200, height: 100), on: first))])
    }

    @Test func escapeWhileAdjustingGoesBackToChoosing() {
        var machine = adjusting()
        #expect(machine.handle(.back) == [.setMode(.area), .highlight(nil)] && machine.isChoosing)
        #expect(machine.handle(.back) == [.hide])
    }

    @Test func aQuickDragIsKeptForAdjustingWhenThePictureComes() {
        var machine = CaptureMachine()
        _ = machine.handle(.trigger(.area, displays: [first], pointer: at(5, 5), options: CaptureOptions(adjusts: true)))
        _ = machine.handle(.pointerDown(at(10, 10), display: 1))
        _ = machine.handle(.pointerUp(at(110, 110)))
        let rect = CGRect(x: 10, y: 10, width: 100, height: 100)
        #expect(machine.handle(.frozen(session: 1, windows: [])) == [.showPictures, .setMode(.adjust), .highlight(.adjusting(rect, display: 1))])
    }

    // MARK: Previous area

    @Test func thePreviousAreaIsCapturedAtOnce() {
        var machine = CaptureMachine()
        let area = PreviousArea(display: 2, rect: CGRect(x: 10, y: 20, width: 300, height: 200))
        #expect(machine.handle(.trigger(.previousArea, displays: [first, second], pointer: at(5, 5), options: CaptureOptions(previousArea: area)))
            == [.freeze(session: 1, displays: [second])])
        #expect(!machine.isChoosing)
        #expect(machine.handle(.frozen(session: 1, windows: [])) == [.deliver(.area(CGRect(x: 1010, y: 20, width: 300, height: 200), on: second))])
    }

    @Test func aPreviousAreaThatFitsNowhereIsReported() {
        var machine = CaptureMachine()
        let area = PreviousArea(display: 7, rect: CGRect(x: 900, y: 20, width: 300, height: 200))
        #expect(machine.handle(.trigger(.previousArea, displays: [first], pointer: at(5, 5), options: CaptureOptions(previousArea: area))) == [.reportAreaGone])
        #expect(machine.isIdle)
        #expect(machine.handle(.trigger(.previousArea, displays: [first], pointer: at(5, 5))) == [] && machine.isIdle, "none yet")
    }
}
