import CoreGraphics
import Testing
@testable import CaptureUI

@Suite struct SizeLabelTests {
    private let bounds = CGRect(x: 0, y: 0, width: 1000, height: 800)
    private func frame(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> CGRect {
        SizeLabel.frame(for: CGRect(x: x, y: y, width: width, height: height), width: 80, in: bounds)
    }

    @Test func belowTheLowerRightCorner() {
        #expect(frame(100, 100, 300, 200) == CGRect(x: 320, y: 308, width: 80, height: 20))
    }

    @Test func aboveWhenThereIsNoRoomBelow() {
        #expect(frame(100, 500, 300, 290).minY == 472)
        #expect(frame(100, 500, 300, 264).minY == 772, "just enough room")
    }

    @Test func insideWhenThereIsNoneAtAll() {
        #expect(frame(0, 0, 1000, 800) == CGRect(x: 912, y: 772, width: 80, height: 20))
        #expect(frame(200, 10, 300, 785) == CGRect(x: 412, y: 767, width: 80, height: 20))
    }

    @Test func neverBeyondTheDisplay() {
        for x in stride(from: CGFloat(0), through: 996, by: 83) {
            for y in stride(from: CGFloat(0), through: 796, by: 99.5) {
                #expect(bounds.contains(frame(x, y, 4, 4)), "\(x) \(y)")
            }
        }
    }

    @Test func sizesAreWholePoints() {
        #expect(SizeLabel.text(for: CGSize(width: 640, height: 400)) == "640 × 400")
        #expect(SizeLabel.text(for: CGSize(width: 10.5, height: 99.5)) == "11 × 100")
    }
}
