import Testing
@testable import SwitcherCore

private final class Machine {
    private var machine = SwitcherMachine()
    init(count: Int = 3, visible: Bool = true) {
        _ = machine.handle(.trigger(.forward, itemCount: count, firstHasFocus: true))
        if visible { _ = machine.handle(.showDelayElapsed) }
    }
    func handle(_ input: SwitcherMachine.Input) -> [SwitcherMachine.Effect] { machine.handle(input) }
    var selection: Int? { machine.selection }
    var isArmed: Bool { machine.isArmed }
}

@Suite struct WindowActionMachineTests {
    @Test func anActionAppliesToTheSelectionAndDisarms() {
        let m = Machine()
        #expect(m.handle(.act(.close, at: nil)) == [.setArmed(false), .perform(.close, at: 1)])
        #expect(m.handle(.holdReleased) == [.endSession], "nothing is switched to")
    }

    @Test func aSecondActionDoesNotRepeatTheRing() {
        let m = Machine()
        _ = m.handle(.act(.minimize, at: nil))
        #expect(m.handle(.act(.minimize, at: nil)) == [.perform(.minimize, at: 1)])
    }

    @Test func anActionOnAnotherTileSelectsItFirst() {
        let m = Machine()
        #expect(m.handle(.act(.close, at: 2)) == [.select(2), .setArmed(false), .perform(.close, at: 2)])
        #expect(m.selection == 2)
    }

    @Test func movingTheSelectionArmsAgain() {
        let m = Machine()
        _ = m.handle(.act(.minimize, at: nil))
        #expect(m.handle(.move(.forward)) == [.select(2), .setArmed(true)])
        #expect(m.handle(.holdReleased) == [.commit(2), .endSession])
    }

    @Test func choosingTheOnlyWindowArmsAgain() {
        let m = Machine(count: 1)
        _ = m.handle(.act(.minimize, at: nil))
        #expect(m.handle(.move(.forward)) == [.setArmed(true)])
    }

    @Test func aJitteringPointerOnTheSameTileDoesNotArm() {
        let m = Machine()
        _ = m.handle(.act(.minimize, at: nil))
        #expect(m.handle(.select(1)).isEmpty)
        #expect(!m.isArmed)
    }

    @Test func clickingATileAlwaysSwitches() {
        let m = Machine()
        _ = m.handle(.act(.minimize, at: nil))
        #expect(m.handle(.activate(1)) == [.commit(1), .endSession])
    }

    @Test func nothingHappensBeforeThePanelIsVisible() {
        let m = Machine(visible: false)
        #expect(m.handle(.act(.quitApp, at: nil)).isEmpty)
        #expect(m.handle(.holdReleased) == [.commit(1), .endSession])
    }

    @Test func nothingToActOn() {
        #expect(Machine(count: 0).handle(.act(.close, at: nil)).isEmpty)
        #expect(Machine().handle(.act(.close, at: 7)).isEmpty)
    }

    @Test func aFailedActionArmsOnlyIfStillSelected() {
        let m = Machine()
        _ = m.handle(.act(.close, at: nil))
        #expect(m.handle(.actionHadNoEffect(at: 0)).isEmpty)
        #expect(m.handle(.actionHadNoEffect(at: 1)) == [.setArmed(true)])
    }

    @Test func theNextSessionStartsArmed() {
        let m = Machine()
        _ = m.handle(.act(.close, at: nil))
        _ = m.handle(.cancel)
        #expect(m.isArmed)
    }

    @Test func titlesFollowTheState() {
        var window = WindowSnapshot(id: WindowID(1), pid: 1, appName: "A", title: "")
        #expect(WindowAction.allCases.map { $0.title(for: window) } == ["Close", "Minimize", "Enter Full Screen", "Hide App", "Quit App"])
        window.isMinimized = true
        window.isFullscreen = true
        window.isAppHidden = true
        #expect(WindowAction.allCases.map { $0.title(for: window) } == ["Close", "Restore", "Exit Full Screen", "Show App", "Quit App"])
    }
}
