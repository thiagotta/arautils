import AraCore
import CoreGraphics
import Testing
@testable import LayoutCore

@Suite struct MemoryTests {
    let window: UInt32 = 42
    let screens = [screenA, screenB, screenC]
    let free = CGRect(x: 300, y: 200, width: 800, height: 500)

    /// Presses a key the way the feature does, returning the request.
    func press(_ key: LayoutKey, _ memory: inout LayoutMemory, frame: CGRect) -> (LayoutOutcome, LayoutMemory.Request?) {
        let situation = memory.situation(of: window, frame: frame, screens: screens)!
        let outcome = LayoutPlanner.step(key, from: situation, screens: screens)
        return (outcome, memory.willArrange(window, from: situation, to: outcome))
    }

    @Test func aFreeWindowIsFree() {
        let memory = LayoutMemory()
        #expect(memory.situation(of: window, frame: free, screens: screens)?.placement == .free)
        #expect(memory.situation(of: window, frame: free, screens: screens)?.screen == screenA)
    }

    @Test func aWindowArrangedElsewhereIsRecognised() {
        // For example by macOS' tiling, or before AraUtils started.
        let memory = LayoutMemory()
        #expect(memory.situation(of: window, frame: frame(.quarter(.top, .right), screenB), screens: screens)?.placement == .quarter(.top, .right))
    }

    @Test func aTerminalAFewPointsShortKeepsItsPlacement() {
        var memory = LayoutMemory()
        let (_, request) = press(LayoutKey(.left), &memory, frame: free)
        let short = CGRect(x: 0, y: 25, width: 953, height: 973)
        memory.didArrange(request!, frame: short)
        #expect(memory.situation(of: window, frame: short, screens: screens)?.placement == .half(.left))
        #expect(LayoutPlanner.step(LayoutKey(.up), from: memory.situation(of: window, frame: short, screens: screens)!, screens: screens)
            == arranged(.quarter(.top, .left), screenA))
    }

    @Test func movedByHandIsFreeAgain() {
        var memory = LayoutMemory()
        let (_, request) = press(LayoutKey(.left), &memory, frame: free)
        memory.didArrange(request!, frame: frame(.half(.left), screenA))
        let dragged = CGRect(x: 700, y: 300, width: 960, height: 980)
        let situation = memory.situation(of: window, frame: dragged, screens: screens)!
        #expect(situation.placement == .free)
        #expect(LayoutPlanner.step(LayoutKey(.right), from: situation, screens: screens) == arranged(.half(.right), screenA))
    }

    @Test func backToBeforeAfterSeveralSteps() {
        var memory = LayoutMemory()
        var current = free
        for arrow in [Arrow.left, .up, .down] {
            let (outcome, request) = press(LayoutKey(arrow), &memory, frame: current)
            guard case .arrange(let target, _, _) = outcome else { Issue.record("no frame"); return }
            memory.didArrange(request!, frame: target)
            current = target
        }
        // Left half again; → goes back to the frame from before the first press.
        #expect(press(LayoutKey(.right), &memory, frame: current).0 == .arrange(frame: free, placement: .free, screen: screenA))
    }

    @Test func theFrameFromBeforeIsReplacedOnlyWhenFree() {
        var memory = LayoutMemory()
        let (first, request) = press(LayoutKey(.up), &memory, frame: free)
        guard case .arrange(let filled, _, _) = first else { Issue.record("no frame"); return }
        memory.didArrange(request!, frame: filled)
        let (_, second) = press(LayoutKey(.left), &memory, frame: filled)
        memory.didArrange(second!, frame: frame(.half(.left), screenA))
        #expect(memory.situation(of: window, frame: frame(.half(.left), screenA), screens: screens)?.before?.frame == free)
    }

    @Test func quickPressesGoOnFromWhereThePreviousWasGoing() {
        // Three screens, free on the rightmost; ← three times before the window has moved: left
        // half of C, right half of B, then its old size on B, as in Windows.
        var memory = LayoutMemory()
        let start = CGRect(x: 3500, y: 100, width: 600, height: 400)
        var outcomes: [LayoutOutcome] = []
        var requests: [LayoutMemory.Request] = []
        for _ in 0..<3 {
            let (outcome, request) = press(LayoutKey(.left), &memory, frame: start)
            outcomes.append(outcome)
            requests.append(request!)
        }
        #expect(outcomes[0] == arranged(.half(.left), screenC))
        #expect(outcomes[1] == arranged(.half(.right), screenB))
        #expect(outcomes[2] == .arrange(frame: CGRect(x: 2115, y: 164, width: 600, height: 400), placement: .free, screen: screenB))
        #expect(memory.isBusy(window))
        // Earlier answers do not count; the latest does.
        memory.didArrange(requests[0], frame: frame(.half(.left), screenC))
        #expect(memory.isBusy(window))
        memory.didArrange(requests[2], frame: CGRect(x: 2115, y: 164, width: 600, height: 400))
        #expect(!memory.isBusy(window))
        #expect(memory.situation(of: window, frame: CGRect(x: 2115, y: 164, width: 600, height: 400), screens: screens)?.placement == .free)
    }

    @Test func aFailedRequestLetsTheFrameDecide() {
        var memory = LayoutMemory()
        let (_, request) = press(LayoutKey(.left), &memory, frame: free)
        memory.didFail(request!)
        #expect(!memory.isBusy(window))
        #expect(memory.situation(of: window, frame: free, screens: screens)?.placement == .free)
    }

    @Test func closedWindowsAreForgotten() {
        var memory = LayoutMemory()
        let (_, request) = press(LayoutKey(.left), &memory, frame: free)
        memory.didArrange(request!, frame: frame(.half(.left), screenA))
        memory.keep([])
        #expect(memory.situation(of: window, frame: frame(.half(.left), screenA), screens: screens)?.before == nil)
    }
}

@Suite struct LayoutSettingsTests {
    @Test func defaultsAreControlOption() {
        #expect(LayoutSettings().modifiers == [.control, .option])
        #expect(LayoutSettings(reading: { _ in nil }).modifiers == [.control, .option])
    }

    @Test func storedValuesRoundTrip() {
        var settings = LayoutSettings()
        settings.modifiers = [.control, .command]
        let stored = settings.stored
        #expect(LayoutSettings(reading: { stored[$0] }).modifiers == [.control, .command])
        settings.modifiers = nil
        let off = settings.stored
        #expect(LayoutSettings(reading: { off[$0] }).modifiers == nil)
    }

    @Test func damagedValuesAreTheDefault() {
        #expect(LayoutSettings(reading: { $0 == "layout.modifiers" ? Int(Modifiers.option.rawValue) : nil }).modifiers == [.control, .option])
        #expect(LayoutSettings(reading: { $0 == "layout.modifiers" ? 300 : nil }).modifiers == [.control, .option])
        #expect(LayoutSettings(reading: { $0 == "layout.modifiers" ? "x" : nil }).modifiers == [.control, .option])
    }

    @Test func eightCombinations() {
        let combos = LayoutSettings.combos(for: [.control, .option])
        #expect(combos.count == 8)
        #expect(LayoutSettings.key(for: KeyCombo(keyCode: KeyCode.leftArrow, modifiers: [.control, .option, .shift]), modifiers: [.control, .option])
            == LayoutKey(.left, otherScreen: true))
        #expect(LayoutSettings.key(for: KeyCombo(keyCode: KeyCode.tab, modifiers: [.control, .option]), modifiers: [.control, .option]) == nil)
    }

    @Test(arguments: [
        (Modifiers.option, LayoutSettings.Problem.needsTwoModifiers),
        (Modifiers.command, .needsTwoModifiers),
        ([.control, .option, .shift], .includesShift),
    ] as [(Modifiers, LayoutSettings.Problem)])
    func basicRefusals(_ modifiers: Modifiers, _ problem: LayoutSettings.Problem) {
        #expect(LayoutSettings.problem(with: modifiers) == problem)
    }

    @Test func switcherModifiersAreRefused() {
        #expect(LayoutSettings.problem(with: [.control, .option], switcherModifiers: [.option]) == nil)
        #expect(LayoutSettings.problem(with: [.control, .option], switcherModifiers: [[.control, .option]]) == .usedBySwitcher([.control, .option]))
        #expect(LayoutSettings.problem(with: [.control, .option], switcherModifiers: [[.control, .option, .command]]) == .usedBySwitcher([.control, .option, .command]))
    }

    @Test func otherShortcutsAndMacOS() {
        let combo = KeyCombo(keyCode: KeyCode.upArrow, modifiers: [.control, .option, .shift])
        #expect(LayoutSettings.problem(with: [.control, .option], others: [combo]) == .usedByAraUtils(combo))
        #expect(LayoutSettings.problem(with: [.control, .option], system: [combo]) == .usedByMacOS(combo))
        #expect(LayoutSettings.problem(with: [.control, .command]) == nil)
    }
}
