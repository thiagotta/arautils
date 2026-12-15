import CoreGraphics
import Testing
@testable import CaptureCore

private let first = DisplaySnapshot(id: 1, frame: CGRect(x: 0, y: 0, width: 1000, height: 800), scale: 2)
private let second = DisplaySnapshot(id: 2, frame: CGRect(x: 1000, y: 0, width: 1000, height: 800), scale: 1)
private let window = ScreenWindow(id: 9, frame: CGRect(x: 100, y: 100, width: 300, height: 200))
private let covered = ScreenWindow(id: 8, frame: CGRect(x: 200, y: 200, width: 400, height: 300))
private func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

@Suite struct CaptureMachineTests {
    private func triggered(_ kind: CaptureKind = .area, pointer: CGPoint = at(5, 5)) -> CaptureMachine {
        var machine = CaptureMachine()
        _ = machine.handle(.trigger(kind, displays: [first, second], pointer: pointer))
        return machine
    }

    private func choosing(windows: [ScreenWindow]? = [window, covered], pointer: CGPoint = at(5, 5)) -> CaptureMachine {
        var machine = triggered(pointer: pointer)
        _ = machine.handle(.frozen(session: 1, windows: windows))
        return machine
    }

    @Test func theDisplaysAreCoveredBeforeAnythingIsCaptured() {
        var machine = CaptureMachine()
        #expect(machine.handle(.trigger(.area, displays: [first, second], pointer: at(5, 5)))
            == [.cover([first, second]), .setMode(.area), .freeze(session: 1, displays: [first, second])])
        #expect(machine.isChoosing)
        #expect(machine.handle(.frozen(session: 1, windows: [])) == [.showPictures])
    }

    @Test func releasingADragCaptures() {
        var machine = choosing()
        #expect(machine.handle(.pointerDown(at(100, 100), display: 1)) == [.highlight(nil)])
        let area = CGRect(x: 100, y: 100, width: 640, height: 400)
        #expect(machine.handle(.pointerMoved(at(740, 500))) == [.highlight(.area(area, display: 1))])
        #expect(machine.handle(.pointerUp(at(740, 500))) == [.hide, .deliver(.area(area, on: first))])
        #expect(machine.isIdle)
    }

    @Test func aDragEndsAtTheEdgeOfItsDisplay() {
        var machine = choosing()
        _ = machine.handle(.pointerDown(at(900, 700), display: 1))
        #expect(machine.handle(.pointerUp(at(1500, 900)))
            == [.hide, .deliver(.area(CGRect(x: 900, y: 700, width: 100, height: 100), on: first))])
    }

    @Test func aClickSelectsNothing() {
        var machine = choosing()
        _ = machine.handle(.pointerDown(at(100, 100), display: 1))
        #expect(machine.handle(.pointerUp(at(103, 300))) == [.highlight(nil)])
        #expect(machine.isChoosing)
        _ = machine.handle(.pointerDown(at(100, 100), display: 1))
        #expect(machine.handle(.pointerUp(at(104, 104))).last == .deliver(.area(CGRect(x: 100, y: 100, width: 4, height: 4), on: first)))
    }

    @Test func aDragBegunWhileFreezingGoesOn() {
        var machine = triggered()
        #expect(machine.handle(.pointerDown(at(10, 10), display: 1)) == [])
        #expect(machine.handle(.pointerMoved(at(50, 60))) == [])
        #expect(machine.handle(.frozen(session: 1, windows: []))
            == [.showPictures, .highlight(.area(CGRect(x: 10, y: 10, width: 40, height: 50), display: 1))])
        #expect(machine.handle(.pointerUp(at(110, 110))).last == .deliver(.area(CGRect(x: 10, y: 10, width: 100, height: 100), on: first)))
    }

    @Test func aDragOverBeforeThePictureIsDelivered() {
        var machine = triggered()
        _ = machine.handle(.pointerDown(at(10, 10), display: 1))
        #expect(machine.handle(.pointerUp(at(110, 110))) == [])
        _ = machine.handle(.pointerMoved(at(500, 500)))
        #expect(machine.handle(.frozen(session: 1, windows: [])) == [.hide, .deliver(.area(CGRect(x: 10, y: 10, width: 100, height: 100), on: first))])

        var clicked = triggered()
        _ = clicked.handle(.pointerDown(at(10, 10), display: 1))
        _ = clicked.handle(.pointerUp(at(10, 10)))
        #expect(clicked.handle(.frozen(session: 1, windows: [])) == [.showPictures] && clicked.isChoosing)
    }

    @Test func backEndsTheDragThenTheCapture() {
        var machine = choosing()
        _ = machine.handle(.pointerDown(at(10, 10), display: 1))
        _ = machine.handle(.pointerMoved(at(200, 200)))
        #expect(machine.handle(.back) == [.highlight(nil)])
        // The button is still down.
        #expect(machine.handle(.pointerMoved(at(300, 300))) == [] && machine.handle(.pointerUp(at(300, 300))) == [])
        #expect(machine.isChoosing)
        #expect(machine.handle(.back) == [.hide] && machine.isIdle)
    }

    @Test func backWhileFreezing() {
        var machine = triggered()
        _ = machine.handle(.pointerDown(at(10, 10), display: 1))
        #expect(machine.handle(.back) == [] && machine.isChoosing)
        #expect(machine.handle(.back) == [.hide] && machine.isIdle)
        #expect(machine.handle(.frozen(session: 1, windows: [])) == [], "comes too late")
    }

    @Test func spaceChoosesWindows() {
        var machine = choosing(pointer: at(250, 250))
        #expect(machine.handle(.space) == [.setMode(.window), .highlight(.window(window.frame, display: 1))])
        #expect(machine.handle(.pointerMoved(at(550, 450))) == [.highlight(.window(covered.frame, display: 1))])
        _ = machine.handle(.pointerDown(at(550, 450), display: 1))
        #expect(machine.handle(.pointerUp(at(551, 450))) == [.hide, .deliver(.window(covered, on: first))])
    }

    @Test func aClickBesideAllWindowsOrLeavingOneCapturesNothing() {
        var machine = choosing()
        _ = machine.handle(.space)
        _ = machine.handle(.pointerDown(at(1500, 5), display: 2))
        #expect(machine.handle(.pointerUp(at(1500, 5))) == [.highlight(nil)] && machine.isChoosing)
        _ = machine.handle(.pointerDown(at(110, 110), display: 1))
        #expect(machine.handle(.pointerUp(at(550, 450))) == [.highlight(.window(covered.frame, display: 1))] && machine.isChoosing)
    }

    @Test func spaceGoesBackToAnArea() {
        var machine = choosing()
        _ = machine.handle(.space)
        #expect(machine.handle(.space) == [.setMode(.area), .highlight(nil)])
        _ = machine.handle(.pointerDown(at(0, 0), display: 1))
        #expect(machine.handle(.space) == [], "while dragging it moves the selection instead")
        _ = machine.handle(.spaceUp)
        #expect(machine.handle(.pointerUp(at(50, 50))).last == .deliver(.area(CGRect(x: 0, y: 0, width: 50, height: 50), on: first)))
    }

    @Test func withoutAListOfWindowsThereAreOnlyAreas() {
        var machine = choosing(windows: nil)
        #expect(machine.handle(.space) == [])
        var freezing = triggered()
        #expect(freezing.handle(.space) == [])
    }

    @Test func theFullScreenIsTheDisplayWithThePointer() {
        var machine = CaptureMachine()
        #expect(machine.handle(.trigger(.fullScreen, displays: [first, second], pointer: at(1500, 5))) == [.freeze(session: 1, displays: [second])])
        #expect(!machine.isChoosing)
        #expect(machine.handle(.interrupted) == [] && machine.handle(.back) == [] && !machine.isIdle)
        #expect(machine.handle(.frozen(session: 1, windows: [])) == [.deliver(.display(second))] && machine.isIdle)
    }

    @Test func pressedTwiceOneCaptureIsUnderWay() {
        for kind in CaptureKind.allCases {
            var machine = choosing()
            #expect(machine.handle(.trigger(kind, displays: [first], pointer: at(1, 1))) == [] && machine.session == 1)
            var freezing = triggered(.fullScreen)
            #expect(freezing.handle(.trigger(kind, displays: [first], pointer: at(1, 1))) == [])
        }
    }

    @Test func interruptionsEndItInEveryState() {
        var freezing = triggered(), dragging = choosing(), picking = choosing(), plain = choosing()
        _ = dragging.handle(.pointerDown(at(1, 1), display: 1))
        _ = picking.handle(.space)
        #expect(freezing.handle(.interrupted) == [.hide] && freezing.isIdle)
        #expect(dragging.handle(.interrupted) == [.hide] && dragging.isIdle)
        #expect(picking.handle(.interrupted) == [.hide] && picking.isIdle)
        #expect(plain.handle(.interrupted) == [.hide] && plain.isIdle)
        #expect(plain.handle(.interrupted) == [])
    }

    @Test func failuresAreReportedOnce() {
        var area = triggered(), full = triggered(.fullScreen), late = choosing()
        #expect(area.handle(.failed(session: 1)) == [.hide, .reportFailure] && area.isIdle)
        #expect(area.handle(.failed(session: 1)) == [])
        #expect(full.handle(.failed(session: 1)) == [.reportFailure] && full.isIdle)
        #expect(late.handle(.failed(session: 1)) == [] && late.isChoosing, "the picture is there")
        var none = CaptureMachine()
        #expect(none.handle(.trigger(.area, displays: [], pointer: .zero)) == [.reportFailure] && none.isIdle)
    }

    @Test func picturesOfAnEarlierCaptureAreDropped() {
        var machine = triggered()
        _ = machine.handle(.interrupted)
        _ = machine.handle(.trigger(.area, displays: [first], pointer: at(1, 1)))
        #expect(machine.handle(.frozen(session: 1, windows: [])) == [] && machine.handle(.failed(session: 1)) == [])
        #expect(machine.handle(.frozen(session: 2, windows: [])) == [.showPictures])
    }
}
