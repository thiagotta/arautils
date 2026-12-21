import CoreGraphics
import Testing
@testable import CaptureCore

@Suite struct PinPlacementTests {
    let visible = CGRect(x: 0, y: 25, width: 1440, height: 875)

    @Test func anAreaStandsWhereItWasCaptured() {
        let area = CGRect(x: 100, y: 200, width: 300, height: 200)
        #expect(PinPlacement.frame(captured: area, size: area.size, visible: visible, existing: []) == area)
    }

    @Test func theFullScreenFitsHalfAndIsCentred() {
        let frame = PinPlacement.frame(captured: nil, size: CGSize(width: 1440, height: 900), visible: visible, existing: [])
        #expect(frame.height == 437.5 && frame.width == 700 && frame.midX == visible.midX && frame.midY == visible.midY)
        let large = CGRect(x: 0, y: 25, width: 1300, height: 300)
        #expect(PinPlacement.frame(captured: large, size: large.size, visible: visible, existing: []).width == 720)
    }

    @Test func aSecondPinOfTheSamePlaceIsMoved() {
        let area = CGRect(x: 100, y: 200, width: 300, height: 200)
        let first = PinPlacement.frame(captured: area, size: area.size, visible: visible, existing: [])
        let second = PinPlacement.frame(captured: area, size: area.size, visible: visible, existing: [first])
        let third = PinPlacement.frame(captured: area, size: area.size, visible: visible, existing: [first, second])
        #expect(second.origin == CGPoint(x: 124, y: 224) && third.origin == CGPoint(x: 148, y: 248))
    }

    @Test func itStaysOnTheVisibleFrame() {
        let underMenuBar = CGRect(x: 1300, y: 0, width: 300, height: 100)
        let frame = PinPlacement.frame(captured: underMenuBar, size: underMenuBar.size, visible: visible, existing: [])
        #expect(frame == CGRect(x: 1140, y: 25, width: 300, height: 100))
    }

    @Test func resizingKeepsThePointUnderThePointer() {
        let size = CGSize(width: 400, height: 200), frame = CGRect(x: 100, y: 100, width: 400, height: 200)
        let smaller = PinPlacement.resized(frame, by: 0.5, around: CGPoint(x: 300, y: 200), size: size, visible: visible)
        #expect(smaller == CGRect(x: 200, y: 150, width: 200, height: 100))
        let tiny = PinPlacement.resized(frame, by: 0.001, around: .zero, size: size, visible: visible)
        #expect(tiny.width == 40 && tiny.height == 20)
        let huge = PinPlacement.resized(frame, by: 100, around: .zero, size: size, visible: visible)
        #expect(huge.width == 1440 && huge.height == 720, "never beyond the visible frame")
        #expect(PinPlacement.actualSize(smaller, size: size, visible: visible) == CGRect(x: 200, y: 150, width: 400, height: 200))
    }

    @Test func pinStandsBetweenShowInFinderAndDelete() {
        #expect(ThumbnailAction.available(copied: true, saved: false) == [.save, .pin, .delete, .close])
        #expect(ThumbnailAction.available(copied: true, saved: true) == [.showInFinder, .pin, .delete, .close])
    }
}
