import CoreGraphics
import Testing
@testable import CaptureCore

@Suite struct WindowChoiceTests {
    private let front = ScreenWindow(id: 1, frame: CGRect(x: 100, y: 100, width: 300, height: 200))
    private let behind = ScreenWindow(id: 2, frame: CGRect(x: 200, y: 200, width: 400, height: 300))

    @Test func theFrontmostWindowUnderThePointerIsMeant() {
        let windows = [front, behind]
        #expect(WindowChoice.window(at: CGPoint(x: 250, y: 250), in: windows) == front)
        #expect(WindowChoice.window(at: CGPoint(x: 550, y: 450), in: windows) == behind, "the visible part of a covered one")
        #expect(WindowChoice.window(at: CGPoint(x: 10, y: 10), in: windows) == nil, "the desktop")
    }

    @Test func onlyWhatPeopleSeeAsAWindowCounts() {
        let others = [
            ScreenWindow(id: 3, frame: front.frame, level: 25), ScreenWindow(id: 4, frame: front.frame, level: -2_147_483_603),
            ScreenWindow(id: 5, frame: front.frame, alpha: 0), ScreenWindow(id: 6, frame: CGRect(x: 100, y: 100, width: 300, height: 1)),
            ScreenWindow(id: 7, frame: CGRect(x: 100, y: 100, width: 10, height: 10)),
        ]
        #expect(WindowChoice.candidates(others + [front, behind]) == [front, behind])
    }
}
