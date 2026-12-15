import CoreGraphics
import Testing
@testable import CaptureCore

private let retina = DisplaySnapshot(id: 1, frame: CGRect(x: 0, y: 0, width: 1512, height: 982), scale: 2)
private let plain = DisplaySnapshot(id: 2, frame: CGRect(x: 1512, y: 0, width: 1920, height: 1080), scale: 1)
private let leftAbove = DisplaySnapshot(id: 3, frame: CGRect(x: -1920, y: -1080, width: 1920, height: 1080), scale: 1)

@Suite struct GeometryTests {
    @Test(arguments: [
        (CGPoint(x: 100, y: 200), CGPoint(x: 740, y: 600)), (CGPoint(x: 740, y: 600), CGPoint(x: 100, y: 200)),
        (CGPoint(x: 740, y: 200), CGPoint(x: 100, y: 600)), (CGPoint(x: 100, y: 600), CGPoint(x: 740, y: 200)),
    ])
    func everyDirectionSelectsTheSame(start: CGPoint, end: CGPoint) {
        let rect = SelectionGeometry.selection(from: start, to: end, on: retina)
        #expect(rect == CGRect(x: 100, y: 200, width: 640, height: 400))
        #expect(SelectionGeometry.pixels(of: rect, on: retina) == CGRect(x: 200, y: 400, width: 1280, height: 800))
    }

    @Test func aSelectionStaysOnItsDisplay() {
        #expect(SelectionGeometry.selection(from: CGPoint(x: 1400, y: 900), to: CGPoint(x: 2000, y: 2000), on: retina)
            == CGRect(x: 1400, y: 900, width: 112, height: 82))
        #expect(SelectionGeometry.selection(from: CGPoint(x: 1600, y: 10), to: CGPoint(x: 1000, y: -50), on: plain)
            == CGRect(x: 1512, y: 0, width: 88, height: 10))
    }

    @Test func edgesGrowToThePixelsTouched() {
        #expect(SelectionGeometry.selection(from: CGPoint(x: 10.3, y: 10.6), to: CGPoint(x: 20.1, y: 20.5), on: retina)
            == CGRect(x: 10, y: 10.5, width: 10.5, height: 10))
        #expect(SelectionGeometry.selection(from: CGPoint(x: 1522.4, y: 10.6), to: CGPoint(x: 1532.1, y: 20), on: plain)
            == CGRect(x: 1522, y: 10, width: 11, height: 10))
        #expect(SelectionGeometry.pixels(of: CGRect(x: 0.1 + 0.2, y: 0, width: 0.7, height: 1), on: plain) == .zero, "not on this display")
    }

    @Test func displaysLeftOfAndAboveTheFirst() {
        let rect = SelectionGeometry.selection(from: CGPoint(x: -1900, y: -1000), to: CGPoint(x: 50, y: 50), on: leftAbove)
        #expect(rect == CGRect(x: -1900, y: -1000, width: 1900, height: 1000))
        #expect(SelectionGeometry.pixels(of: rect, on: leftAbove) == CGRect(x: 20, y: 80, width: 1900, height: 1000))
    }

    @Test func aWholeDisplayIsItsWholePicture() {
        for display in [retina, plain, leftAbove] {
            #expect(SelectionGeometry.pixels(of: display.frame, on: display)
                == CGRect(x: 0, y: 0, width: display.frame.width * display.scale, height: display.frame.height * display.scale))
        }
    }

    @Test func tooSmallIsAClick() {
        #expect(!SelectionGeometry.isLargeEnough(CGRect(x: 0, y: 0, width: 300, height: 3.5)))
        #expect(!SelectionGeometry.isLargeEnough(.zero))
        #expect(SelectionGeometry.isLargeEnough(CGRect(x: 0, y: 0, width: 4, height: 4)))
    }
}
