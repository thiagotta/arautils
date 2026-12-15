import CaptureCore
import CoreGraphics
import Testing
@testable import CaptureUI

@MainActor @Suite struct MagnifierTests {
    private let bounds = CGRect(x: 0, y: 0, width: 1000, height: 800)
    private func frame(_ x: CGFloat, _ y: CGFloat, avoiding label: CGRect? = nil) -> CGRect {
        MagnifierPlacement.frame(at: CGPoint(x: x, y: y), size: 120, in: bounds, avoiding: label)
    }

    @Test func belowAndRightOfThePointer() {
        #expect(frame(100, 100) == CGRect(x: 124, y: 124, width: 120, height: 120))
    }

    @Test func onTheOtherSideAtEachEdge() {
        #expect(frame(950, 100).minX == 806, "left")
        #expect(frame(100, 750).minY == 606, "above")
        #expect(frame(990, 790) == CGRect(x: 846, y: 646, width: 120, height: 120), "lower right corner")
        #expect(frame(0, 0).origin == CGPoint(x: 24, y: 24), "upper left corner")
    }

    @Test func neverUnderThePointerAndAlwaysWhole() {
        for x in stride(from: CGFloat(0), through: 999, by: 37) {
            for y in stride(from: CGFloat(0), through: 799, by: 41) {
                let rect = frame(x, y)
                #expect(bounds.contains(rect) && !rect.insetBy(dx: -1, dy: -1).contains(CGPoint(x: x, y: y)), "\(x) \(y)")
            }
        }
    }

    @Test func awayFromTheSizeLabel() {
        let label = CGRect(x: 250, y: 150, width: 80, height: 20)
        #expect(frame(200, 100, avoiding: label) == CGRect(x: 56, y: 124, width: 120, height: 120), "to the left instead")
        let cornered = CGRect(x: 150, y: 160, width: 80, height: 20)
        #expect(frame(100, 100, avoiding: cornered).minX == 124, "where nothing else fits, it may cover the label")
    }

    @Test func thePixelsAroundThePointer() {
        let display = DisplaySnapshot(id: 1, frame: CGRect(x: 0, y: 0, width: 1000, height: 800), scale: 2)
        let (pixels, inside) = MagnifierPlacement.visible(around: CGPoint(x: 100.2, y: 50.7), on: display)
        #expect(pixels == CGRect(x: 193, y: 94, width: 15, height: 15))
        #expect(inside == CGRect(x: 0, y: 0, width: 120, height: 120))
    }

    @Test func fewerPixelsAtTheEdge() {
        let display = DisplaySnapshot(id: 1, frame: CGRect(x: 0, y: 0, width: 1000, height: 800), scale: 1)
        let (pixels, inside) = MagnifierPlacement.visible(around: CGPoint(x: 2, y: 799), on: display)
        #expect(pixels == CGRect(x: 0, y: 792, width: 10, height: 8))
        #expect(inside == CGRect(x: 40, y: 0, width: 80, height: 64))
    }
}
