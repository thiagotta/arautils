import Testing
@testable import SwitcherCore

/// A reference wrapper so tests can call the mutating `handle` inside `#expect`.
private final class Session {
    private var machine = SwitcherMachine()
    func handle(_ input: SwitcherMachine.Input) -> [SwitcherMachine.Effect] { machine.handle(input) }
    var phase: SwitcherMachine.Phase { machine.phase }
    var selection: Int? { machine.selection }
    var count: Int { machine.count }
}

@Suite struct SwitcherMachineTests {
    private typealias Effect = SwitcherMachine.Effect

    private func opened(_ direction: SwitcherMachine.Direction = .forward, count: Int = 3,
                        firstHasFocus: Bool = true, visible: Bool = true) -> Session {
        let machine = Session()
        _ = machine.handle(.trigger(direction, itemCount: count, firstHasFocus: firstHasFocus))
        if visible { _ = machine.handle(.showDelayElapsed) }
        return machine
    }

    @Test func forwardSummonSelectsTheSecondWindow() {
        let machine = Session()
        let effects = machine.handle(.trigger(.forward, itemCount: 3, firstHasFocus: true))
        #expect(effects == [.beginSession])
        #expect(machine.phase == .pending)
        #expect(machine.selection == 1)
    }

    @Test func backwardSummonSelectsTheLastWindow() {
        #expect(opened(.backward).selection == 2)
    }

    @Test func summonSelectsTheFirstWindowWhenFocusIsElsewhere() {
        #expect(opened(firstHasFocus: false).selection == 0)
    }

    @Test func summonWithASingleWindowSelectsIt() {
        #expect(opened(count: 1).selection == 0)
    }

    @Test func holdingPastTheDelayPresentsThePanel() {
        let machine = opened(visible: false)
        #expect(machine.handle(.showDelayElapsed) == [.present(selection: 1)])
        #expect(machine.phase == .visible)
    }

    @Test func triggerStepsForwardAndWraps() {
        let machine = opened()
        #expect(machine.handle(.trigger(.forward, itemCount: 99, firstHasFocus: false)) == [.select(2)])
        #expect(machine.handle(.trigger(.forward, itemCount: 99, firstHasFocus: false)) == [.select(0)])
        #expect(machine.count == 3, "the list is fixed for the session")
    }

    @Test func shiftTriggerStepsBackwardAndWraps() {
        let machine = opened()
        #expect(machine.handle(.trigger(.backward, itemCount: 3, firstHasFocus: true)) == [.select(0)])
        #expect(machine.handle(.trigger(.backward, itemCount: 3, firstHasFocus: true)) == [.select(2)])
    }

    @Test func arrowsMoveTheSelection() {
        let machine = opened()
        #expect(machine.handle(.move(.forward)) == [.select(2)])
        #expect(machine.handle(.move(.backward)) == [.select(1)])
    }

    @Test func releaseCommitsTheSelectionAndEndsTheSession() {
        let machine = opened()
        #expect(machine.handle(.holdReleased) == [.commit(1), .endSession])
        #expect(machine.phase == .idle)
    }

    @Test func quickTapCommitsWithoutPresenting() {
        let machine = opened(visible: false)
        #expect(machine.handle(.holdReleased) == [.commit(1), .endSession])
        #expect(machine.handle(.showDelayElapsed).isEmpty, "a late timer must not present")
    }

    @Test func steppingWhilePendingIsSilentButCounts() {
        let machine = opened(visible: false)
        #expect(machine.handle(.trigger(.forward, itemCount: 3, firstHasFocus: true)).isEmpty)
        #expect(machine.handle(.showDelayElapsed) == [.present(selection: 2)])
    }

    @Test func escapeCancelsAndALaterReleaseDoesNothing() {
        let machine = opened()
        #expect(machine.handle(.cancel) == [.endSession])
        #expect(machine.handle(.holdReleased).isEmpty)
        #expect(machine.handle(.move(.forward)).isEmpty)
    }

    @Test func emptyCatalogShowsTheEmptyStateAndCommitsNothing() {
        let machine = Session()
        #expect(machine.handle(.trigger(.forward, itemCount: 0, firstHasFocus: false)) == [.beginSession])
        #expect(machine.handle(.showDelayElapsed) == [.present(selection: nil)])
        #expect(machine.handle(.trigger(.forward, itemCount: 0, firstHasFocus: false)).isEmpty)
        #expect(machine.handle(.holdReleased) == [.endSession])
    }

    @Test func singleWindowDoesNotReselect() {
        let machine = opened(count: 1)
        #expect(machine.handle(.move(.forward)).isEmpty)
        #expect(machine.selection == 0)
    }

    @Test func closingTheSelectedWindowSelectsTheNearestRemaining() {
        let machine = opened() // A, B, C with B selected
        #expect(machine.handle(.itemRemoved(at: 1)) == [.removeItem(at: 1, selection: 1)])
        #expect(machine.count == 2)
    }

    @Test func closingTheLastSelectedWindowSelectsThePrevious() {
        let machine = opened(.backward) // C selected
        #expect(machine.handle(.itemRemoved(at: 2)) == [.removeItem(at: 2, selection: 1)])
    }

    @Test func closingAnEarlierWindowKeepsTheSameWindowSelected() {
        let machine = opened(.backward) // index 2 selected
        #expect(machine.handle(.itemRemoved(at: 0)) == [.removeItem(at: 0, selection: 1)])
    }

    @Test func closingEveryWindowLeavesNothingToCommit() {
        let machine = opened(count: 1)
        #expect(machine.handle(.itemRemoved(at: 0)) == [.removeItem(at: 0, selection: nil)])
        #expect(machine.handle(.holdReleased) == [.endSession])
    }

    @Test func inputsWhileIdleDoNothing() {
        let machine = Session()
        for input in [SwitcherMachine.Input.move(.forward), .holdReleased, .cancel, .showDelayElapsed, .itemRemoved(at: 0)] {
            #expect(machine.handle(input).isEmpty)
        }
        #expect(machine.phase == .idle)
    }

    // MARK: Direct selection and activation

    @Test func selectMovesTheVisibleSelection() {
        let machine = opened()
        #expect(machine.handle(.select(2)) == [.select(2)])
        #expect(machine.selection == 2)
    }

    @Test func selectingTheCurrentIndexDoesNothing() {
        let machine = opened()
        #expect(machine.handle(.select(1)).isEmpty)
    }

    @Test func selectBeforeThePanelIsShownIsRememberedSilently() {
        let machine = opened(visible: false)
        #expect(machine.handle(.select(2)).isEmpty)
        #expect(machine.handle(.showDelayElapsed) == [.present(selection: 2)])
    }

    @Test func selectOutOfRangeIsIgnored() {
        let machine = opened()
        #expect(machine.handle(.select(3)).isEmpty)
        #expect(machine.handle(.select(-1)).isEmpty)
        #expect(machine.selection == 1)
    }

    @Test func activateCommitsThatIndexAndEndsTheSession() {
        let machine = opened()
        #expect(machine.handle(.activate(0)) == [.commit(0), .endSession])
        #expect(machine.phase == .idle)
        #expect(machine.selection == nil)
    }

    @Test func activateOutOfRangeLeavesTheSessionOpen() {
        let machine = opened()
        #expect(machine.handle(.activate(9)).isEmpty)
        #expect(machine.phase == .visible)
    }

    @Test func selectAndActivateDoNothingWhenIdle() {
        let machine = Session()
        #expect(machine.handle(.select(0)).isEmpty)
        #expect(machine.handle(.activate(0)).isEmpty)
    }
}
