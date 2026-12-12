import CoreGraphics
import Testing
@testable import SwitcherCore

/// A reference wrapper so tests can call the mutating `admits` inside `#expect`.
private final class Gate {
    private var gate: PointerGate
    init(_ gate: PointerGate) { self.gate = gate }
    func admits(_ point: CGPoint) -> Bool { gate.admits(point) }
}

@Suite struct PointerGateTests {
    @Test func aRestingOrJitteringPointerIsIgnored() {
        let gate = Gate(PointerGate(origin: CGPoint(x: 100, y: 100)))
        #expect(!gate.admits(CGPoint(x: 100, y: 100)))
        #expect(!gate.admits(CGPoint(x: 103, y: 100)))
        #expect(!gate.admits(CGPoint(x: 108, y: 108)), "11.3 pt of travel is still under the threshold")
    }

    @Test func realTravelOpensTheGateForTheRestOfTheSession() {
        let gate = Gate(PointerGate(origin: CGPoint(x: 100, y: 100)))
        #expect(gate.admits(CGPoint(x: 100, y: 112)))
        #expect(gate.admits(CGPoint(x: 100, y: 100)), "once open, returning to the start still counts")
    }

    @Test func thresholdIsConfigurable() {
        let gate = Gate(PointerGate(origin: .zero, threshold: 2))
        #expect(gate.admits(CGPoint(x: 2, y: 0)))
    }
}

@Suite struct SearchClicksTests {
    @Test func windowsThatHelpTypingAreNotOutside() {
        let candidates = (frame: CGRect(x: 0, y: 0, width: 100, height: 50), layer: 101, alpha: 1.0)
        let document = (frame: CGRect(x: 0, y: 0, width: 800, height: 600), layer: 0, alpha: 1.0)
        let invisible = (frame: CGRect(x: 0, y: 0, width: 2000, height: 2000), layer: 1000, alpha: 0.0)
        #expect(SearchClicks.isOverlay(at: CGPoint(x: 10, y: 10), windows: [invisible, candidates, document]))
        #expect(!SearchClicks.isOverlay(at: CGPoint(x: 300, y: 300), windows: [invisible, candidates, document]))
        #expect(!SearchClicks.isOverlay(at: CGPoint(x: 900, y: 900), windows: [candidates, document]))
    }
}
