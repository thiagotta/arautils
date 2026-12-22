import CoreGraphics
import Testing
@testable import LayoutCore

@Suite struct DragTests {
    @Test func cornersSidesAndTheTop() {
        // Screen A: 1920 × 1080; a fifth is 384 across and 216 down.
        #expect(DropZones.placement(at: CGPoint(x: 10, y: 10), on: screenA) == .quarter(.top, .left))
        #expect(DropZones.placement(at: CGPoint(x: 1900, y: 1070), on: screenA) == .quarter(.bottom, .right))
        #expect(DropZones.placement(at: CGPoint(x: 100, y: 540), on: screenA) == .half(.left))
        #expect(DropZones.placement(at: CGPoint(x: 1600, y: 540), on: screenA) == .half(.right))
        #expect(DropZones.placement(at: CGPoint(x: 960, y: 100), on: screenA) == .fill)
        #expect(DropZones.placement(at: CGPoint(x: 960, y: 540), on: screenA) == nil, "the middle")
        #expect(DropZones.placement(at: CGPoint(x: 960, y: 1000), on: screenA) == nil, "the bottom edge has no zone")
    }

    @Test func bothSidesOfASharedEdge() {
        let screens = [screenA, screenB]
        let left = DropZones.target(at: CGPoint(x: 1915, y: 540), screens: screens)
        #expect(left?.screen == screenA && left?.placement == .half(.right) && left?.frame == CGRect(x: 960, y: 25, width: 960, height: 980))
        let right = DropZones.target(at: CGPoint(x: 1925, y: 540), screens: screens)
        #expect(right?.screen == screenB && right?.placement == .half(.left) && right?.frame == CGRect(x: 1920, y: 100, width: 720, height: 900))
        #expect(DropZones.target(at: CGPoint(x: 1925, y: 50), screens: screens) == nil, "above screen B is no screen")
    }

    private func dragging(shift: Bool = true) -> WindowDrag {
        var drag = WindowDrag()
        drag.pressed(window: 7, frame: CGRect(x: 500, y: 300, width: 800, height: 600))
        drag.windowIsAt(CGRect(x: 520, y: 310, width: 800, height: 600))
        drag.pointer(at: CGPoint(x: 50, y: 540), shift: shift, screens: [screenA])
        return drag
    }

    @Test func aMovingWindowWithShiftDropsOnItsZone() {
        var drag = dragging()
        #expect(drag.isMoving && drag.target?.placement == .half(.left))
        let drop = drag.released()
        #expect(drop == WindowDrag.Drop(window: 7, target: DropZones.target(at: CGPoint(x: 50, y: 540), screens: [screenA])!, from: CGRect(x: 500, y: 300, width: 800, height: 600)))
        #expect(drag.window == nil && drag.target == nil, "forgotten after")
    }

    @Test func withoutShiftOrAfterLettingGoOfItNothing() {
        var drag = dragging(shift: false)
        #expect(drag.target == nil && drag.released() == nil)
        drag = dragging()
        drag.pointer(at: CGPoint(x: 50, y: 540), shift: false, screens: [screenA])
        #expect(drag.released() == nil)
    }

    @Test func aWindowThatDoesNotMoveIsNotDragged() {
        var drag = WindowDrag()
        drag.pressed(window: 7, frame: CGRect(x: 500, y: 300, width: 800, height: 600))
        // Selecting text with ⇧: the window stays; resizing: the size changes.
        drag.windowIsAt(CGRect(x: 501, y: 300, width: 800, height: 600))
        drag.pointer(at: CGPoint(x: 50, y: 540), shift: true, screens: [screenA])
        #expect(!drag.isMoving && drag.target == nil && drag.wantsFrame)
        drag.windowIsAt(CGRect(x: 400, y: 300, width: 900, height: 600))
        #expect(!drag.isMoving)
        drag.pressed(window: nil, frame: nil)
        #expect(!drag.wantsFrame && drag.released() == nil, "a press on no window")
    }

    @Test func theSettingIsKept() {
        var settings = LayoutSettings()
        #expect(settings.dropZones)
        settings.dropZones = false
        let stored = settings.stored
        #expect(LayoutSettings(reading: { stored[$0] }).dropZones == false)
        #expect(LayoutSettings(reading: { _ in nil }).dropZones)
    }
}
