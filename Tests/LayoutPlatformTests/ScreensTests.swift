import CoreGraphics
import Testing
@testable import LayoutPlatform

@Suite struct ScreensTests {
    @Test func thePrimaryScreenIsTurnedAround() {
        // 1080 high, menu bar 25 at the top, Dock 75 at the bottom.
        let screen = LayoutScreens.convert(
            id: 1, frame: CGRect(x: 0, y: 0, width: 1920, height: 1080), visible: CGRect(x: 0, y: 75, width: 1920, height: 980), primaryHeight: 1080
        )
        #expect(screen.frame == CGRect(x: 0, y: 0, width: 1920, height: 1080))
        #expect(screen.usable == CGRect(x: 0, y: 25, width: 1920, height: 980))
    }

    @Test func aScreenAboveThePrimaryHasNegativeY() {
        let screen = LayoutScreens.convert(
            id: 2, frame: CGRect(x: 200, y: 1080, width: 1600, height: 1200), visible: CGRect(x: 200, y: 1080, width: 1600, height: 1175), primaryHeight: 1080
        )
        #expect(screen.frame == CGRect(x: 200, y: -1200, width: 1600, height: 1200))
        #expect(screen.usable == CGRect(x: 200, y: -1175, width: 1600, height: 1175))
    }
}
