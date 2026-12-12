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
