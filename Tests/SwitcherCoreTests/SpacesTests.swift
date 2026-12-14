import CoreGraphics
import Testing
@testable import SwitcherCore

private func desktop(_ id: UInt64) -> SpaceLayout.Space { .init(SpaceID(id), .desktop) }
private func full(_ id: UInt64) -> SpaceLayout.Space { .init(SpaceID(id), .fullscreen) }

/// Desktop 1 (showing), a full-screen Space, Desktop 2.
private let layout = SpaceLayout(displays: [.init(spaces: [desktop(10), full(11), desktop(12)], current: SpaceID(10))])

@Suite struct SpaceLayoutTests {
    @Test func desktopsAreNumberedWithoutCountingFullScreenSpaces() {
        #expect(layout.otherSpace(for: [SpaceID(12)]) == .desktop(2))
        #expect(layout.otherSpace(for: [SpaceID(11)]) == .fullscreen)
    }

    @Test func aShowingSpaceIsNotElsewhere() {
        #expect(layout.otherSpace(for: [SpaceID(10)]) == nil)
    }

    @Test func aWindowOnAllDesktopsIsNotElsewhere() {
        #expect(layout.otherSpace(for: [SpaceID(10), SpaceID(12)]) == nil)
    }

    @Test func everyDisplayHasAShowingSpaceAndNumberingContinues() {
        let two = SpaceLayout(displays: [
            .init(spaces: [desktop(1), desktop(2)], current: SpaceID(1)),
            .init(spaces: [desktop(3), desktop(4)], current: SpaceID(3)),
        ])
        #expect(two.otherSpace(for: [SpaceID(3)]) == nil)
        #expect(two.otherSpace(for: [SpaceID(2)]) == .desktop(2))
        #expect(two.otherSpace(for: [SpaceID(4)]) == .desktop(4))
    }

    @Test func unknownSpacesAreNotClaimedToBeElsewhere() {
        #expect(layout.otherSpace(for: []) == nil)
        #expect(layout.otherSpace(for: [SpaceID(99)]) == nil)
        #expect(SpaceLayout().otherSpace(for: [SpaceID(10)]) == nil)
    }
}

@Suite struct WindowReconcilerTests {
    private func census(_ windows: [UInt32: WindowCensus.Entry]) -> WindowCensus {
        WindowCensus(layout: layout, windows: Dictionary(uniqueKeysWithValues: windows.map { (WindowID($0), $1) }))
    }

    private func lookups(_ windows: [UInt32: WindowCensus.Entry], listed: [UInt32] = [], known: [UInt32] = []) -> [UInt32] {
        WindowReconciler.lookups(
            pid: 1, listed: Set(listed.map(WindowID.init)), known: Set(known.map(WindowID.init)), census: census(windows)
        ).map(\.raw)
    }

    private let here = [SpaceID(10)]
    private let elsewhere = [SpaceID(12)]

    @Test func visibleWindowsElsewhereAreLookedUpKnownOnesFirst() {
        let found = lookups([
            5: .init(pid: 1, spaces: elsewhere, isVisible: true),
            6: .init(pid: 1, spaces: [SpaceID(11)], isVisible: true),
            7: .init(pid: 1, spaces: elsewhere, isVisible: true),
        ], known: [7])
        #expect(found == [7, 5, 6])
    }

    @Test func listedWindowsAndOtherAppsAreNotLookedUp() {
        let found = lookups([
            5: .init(pid: 1, spaces: elsewhere, isVisible: true),
            6: .init(pid: 2, spaces: elsewhere, isVisible: true),
        ], listed: [5])
        #expect(found.isEmpty)
    }

    @Test func unknownWindowsThatAreClosedTinyOrHereAreIgnored() {
        let found = lookups([
            5: .init(pid: 1, spaces: elsewhere, isVisible: false),
            6: .init(pid: 1, spaces: elsewhere, isVisible: true, size: CGSize(width: 1470, height: 33)),
            7: .init(pid: 1, spaces: here, isVisible: true),
        ])
        #expect(found.isEmpty)
    }

    @Test func aKnownWindowIsLookedUpEvenWhenNotVisible() {
        #expect(lookups([5: .init(pid: 1, spaces: elsewhere, isVisible: false)], known: [5]) == [5])
    }

    @Test func aKnownWindowTheWindowServerNoLongerHasIsGone() {
        #expect(lookups([:], known: [5]).isEmpty)
    }

    private func verdict(visible: Bool, minimized: Bool = false, hidden: Bool = false, described: Bool = true, elsewhere: Bool = true) -> WindowReconciler.Verdict {
        let facts = described ? WindowFacts(id: WindowID(5), pid: 1, title: "W", isMinimized: minimized) : nil
        return WindowReconciler.verdict(
            facts: facts, entry: .init(pid: 1, spaces: [SpaceID(12)], isVisible: visible),
            isElsewhere: elsewhere, appIsHidden: hidden
        )
    }

    @Test func closedWindowsStillInMemoryAreDropped() {
        #expect(verdict(visible: false) == .drop)
    }

    @Test func visibleMinimisedAndHiddenWindowsAreListed() {
        for verdict in [verdict(visible: true), verdict(visible: false, minimized: true), verdict(visible: false, hidden: true)] {
            guard case .list = verdict else {
                Issue.record("expected the window to be listed, got \(verdict)")
                continue
            }
        }
    }

    @Test func noAnswerKeepsAWindowThatIsStillElsewhere() {
        #expect(verdict(visible: true, described: false) == .keepIfKnown)
        #expect(verdict(visible: false, hidden: true, described: false) == .keepIfKnown)
    }

    @Test func noAnswerMeansClosedWhenTheAppWouldHaveListedIt() {
        #expect(verdict(visible: true, described: false, elsewhere: false) == .drop)
        #expect(verdict(visible: false, described: false) == .drop)
    }
}

@Suite struct CatalogSpacesTests {
    private func catalog() -> WindowCatalog {
        var catalog = WindowCatalog()
        catalog.apply(.appUpdated(AppFacts(pid: 1, name: "App")))
        catalog.apply(.spacesChanged(layout))
        catalog.apply(.appScanned(pid: 1, .answered([
            WindowFacts(id: WindowID(1), pid: 1, title: "Here", spaces: [SpaceID(10)]),
            WindowFacts(id: WindowID(2), pid: 1, title: "There", spaces: [SpaceID(12)]),
        ])))
        return catalog
    }

    @Test func onlyWindowsElsewhereAreMarked() {
        #expect(catalog().ordered.map(\.otherDesktop) == [nil, 2])
    }

    @Test func switchingDesktopsMovesTheMarksWithoutAScan() {
        var catalog = catalog()
        let changed = catalog.apply(.spacesChanged(
            SpaceLayout(displays: [.init(spaces: [desktop(10), full(11), desktop(12)], current: SpaceID(12))])
        ))
        #expect(changed)
        #expect(catalog.ordered.map(\.otherDesktop) == [1, nil])
    }

    @Test func theSameLayoutIsNotAChange() {
        var catalog = catalog()
        let changed = catalog.apply(.spacesChanged(layout))
        #expect(!changed)
    }

    @Test func anUndescribedWindowKeepsItsEntryAndCreatesNone() {
        var catalog = catalog()
        visit(2, &catalog)
        catalog.apply(.appScanned(pid: 1, .answered(
            [WindowFacts(id: WindowID(1), pid: 1, title: "Here", spaces: [SpaceID(10)])],
            undescribed: [WindowID(2): [], WindowID(3): [SpaceID(12)]]
        )))
        #expect(catalog.ordered.map(\.title) == ["There", "Here"])
        #expect(catalog.ordered.map(\.otherDesktop) == [2, nil], "its Space is unchanged when unknown")
    }

    /// Focuses window 2 on Desktop 2, then returns to Desktop 1.
    private func visit(_ id: UInt32, _ catalog: inout WindowCatalog) {
        catalog.apply(.spacesChanged(SpaceLayout(displays: [.init(spaces: [desktop(10), full(11), desktop(12)], current: SpaceID(12))])))
        catalog.apply(.windowFocused(WindowID(id)))
        catalog.apply(.spacesChanged(layout))
    }

    @Test func aWindowLeftBehindLosesFocusButKeepsItsPlace() {
        var catalog = catalog()
        visit(2, &catalog)
        #expect(catalog.focusedWindow == nil)
        #expect(catalog.ordered.map(\.title) == ["There", "Here"])
    }

    @Test func focusReportedForAWindowElsewhereIsIgnored() {
        var catalog = catalog()
        catalog.apply(.windowFocused(WindowID(1)))
        let changed = catalog.apply(.windowFocused(WindowID(2)))
        #expect(!changed)
        #expect(catalog.focusedWindow == WindowID(1))
        #expect(catalog.ordered.first?.title == "Here")
    }

    @Test func anUndescribedWindowThatMovedGetsItsNewDesktop() {
        var catalog = catalog()
        catalog.apply(.appScanned(pid: 1, .answered([], undescribed: [WindowID(1): [SpaceID(12)], WindowID(2): [SpaceID(12)]])))
        #expect(catalog.ordered.map(\.otherDesktop) == [2, 2])
    }

    @Test func fullScreenAndMinimisedWindowsCarryNoDesktop() {
        let fullscreen = WindowSnapshot(id: WindowID(1), pid: 1, appName: "A", title: "", isFullscreen: true, otherSpace: .fullscreen)
        let minimised = WindowSnapshot(id: WindowID(2), pid: 1, appName: "A", title: "", isMinimized: true, otherSpace: .desktop(2))
        #expect(fullscreen.otherDesktop == nil)
        #expect(minimised.otherDesktop == nil)
    }

    @Test func voiceOverNamesTheDesktop() {
        let window = WindowSnapshot(id: WindowID(1), pid: 1, appName: "Mail", title: "Inbox", otherSpace: .desktop(2))
        #expect(SelectionAnnouncement.text(for: window, position: 3, total: 9) == "Mail, Inbox, Desktop 2, 3 of 9")
    }
}

@Suite struct FocusRepairTests {
    private static let target: Int32 = 1, origin: Int32 = 2, other: Int32 = 3

    /// Feeds one switch a sequence of moments and returns the decisions taken.
    private func decisions(_ checks: [(front: Int32?, focused: UInt32?, clicked: Bool)], origin: Int32 = origin) -> [FocusRepair.Decision] {
        var repair = FocusRepair(target: WindowID(5), targetPID: Self.target, originPID: origin)
        return checks.map { repair.check(frontmostPID: $0.front, focusedWindow: $0.focused.map(WindowID.init), userClicked: $0.clicked) }
    }

    @Test func theChosenWindowHasFocus() {
        #expect(decisions([(Self.target, 5, false)]) == [.arrived])
        #expect(decisions([(Self.target, 5, true)]) == [.arrived])
    }

    @Test func anotherWindowOfTheAppHasFocus() {
        #expect(decisions([(Self.target, 6, false), (Self.target, 5, false)]) == [.retry, .arrived])
        #expect(decisions([(Self.target, nil, false)]) == [.retry])
    }

    @Test func theSwitchHasNotHappened() {
        #expect(decisions([(Self.origin, 9, false), (Self.origin, 9, false)]) == [.retry, .retry])
    }

    @Test func afterArrivingTheUserIsInCharge() {
        #expect(decisions([(Self.target, 5, false), (Self.origin, 9, false)]) == [.arrived, .leaveAlone], "went back")
        #expect(decisions([(Self.target, 5, false), (Self.target, 7, false)]) == [.arrived, .leaveAlone], "opened a new window")
    }

    @Test func goingBackBeforeTheFirstCheckIsRespected() {
        var repair = FocusRepair(target: WindowID(5), targetPID: Self.target, originPID: Self.origin)
        repair.noteFrontmost(Self.origin)
        repair.noteFrontmost(Self.target)
        #expect(repair.check(frontmostPID: Self.origin, focusedWindow: nil, userClicked: false) == .leaveAlone)
    }

    @Test func theUserMovedOn() {
        #expect(decisions([(Self.other, 9, false), (Self.target, 6, false)]) == [.leaveAlone, .leaveAlone])
        #expect(decisions([(Self.target, 6, true)]) == [.leaveAlone])
        #expect(decisions([(nil, nil, false)]) == [.leaveAlone])
    }
}

@MainActor @Suite struct EarliestTimerTests {
    private let scheduler = FakeScheduler()

    @Test func anUrgentRequestOvertakesALaterOne() {
        let timer = EarliestTimer(scheduler: scheduler)
        var fired: [String] = []
        timer.schedule(after: 1) { fired.append("later") }
        timer.schedule(after: 0.05) { fired.append("urgent") }
        scheduler.advance(by: 0.05)
        #expect(fired == ["urgent"])
        scheduler.advance(by: 2)
        #expect(fired == ["urgent"], "the action runs once")
    }

    @Test func repeatedRequestsDoNotPostponeIt() {
        let timer = EarliestTimer(scheduler: scheduler)
        var count = 0
        for _ in 0..<5 {
            timer.schedule(after: 0.3) { count += 1 }
            scheduler.advance(by: 0.1)
        }
        #expect(count == 1)
    }

    @Test func itCanBeUsedAgainAndCancelled() {
        let timer = EarliestTimer(scheduler: scheduler)
        var count = 0
        timer.schedule(after: 0.1) { count += 1 }
        scheduler.advance(by: 0.1)
        timer.schedule(after: 0.1) { count += 1 }
        scheduler.advance(by: 0.1)
        timer.schedule(after: 0.1) { count += 1 }
        timer.cancel()
        scheduler.advance(by: 1)
        #expect(count == 2)
    }
}

@Suite struct TabsBehindTests {
    private let census = WindowCensus(
        layout: SpaceLayout(), windows: [WindowID(1): .init(pid: 1, spaces: [SpaceID(1)], isVisible: false), WindowID(4): .init(pid: 1, spaces: [SpaceID(1)], isVisible: true)]
    )

    private func facts(_ id: UInt32, minimized: Bool = true, width: CGFloat = 800) -> WindowFacts {
        WindowFacts(id: WindowID(id), pid: 1, title: "\(id)", size: CGSize(width: width, height: 600), isMinimized: minimized)
    }

    @Test func theTabsOfAMinimisedWindowAreOneWindow() {
        let listed = [facts(1), facts(2), facts(3), facts(4, minimized: false)]
        #expect(WindowReconciler.tabsBehind(listed, census: census, appIsHidden: false) == [WindowID(2), WindowID(3)])
    }

    @Test func aWindowThatOnlyLacksAnAnswerStays() {
        #expect(WindowReconciler.tabsBehind([facts(1), facts(2, width: 500)], census: census, appIsHidden: false).isEmpty, "another size")
        #expect(WindowReconciler.tabsBehind([facts(2), facts(3)], census: census, appIsHidden: false).isEmpty, "no window they could belong to")
        #expect(WindowReconciler.tabsBehind([facts(4, minimized: false), facts(2, minimized: false)], census: census, appIsHidden: false).isEmpty, "just opened")
    }

    @Test func aFloatingWindowIsNoTab() {
        var census = census
        census.floating = [WindowID(2)]
        #expect(WindowReconciler.tabsBehind([facts(1), facts(2)], census: census, appIsHidden: true).isEmpty)
    }

    @Test func aHiddenAppMayHaveMoreWindowsThanItSays() {
        let one: Set = [WindowID(1)], both: Set = [WindowID(1), WindowID(4)]
        #expect(WindowReconciler.mayHideMore(pid: 1, listed: [], known: one, census: census))
        #expect(!WindowReconciler.mayHideMore(pid: 1, listed: one, known: both, census: census))
        #expect(!WindowReconciler.mayHideMore(pid: 2, listed: [], known: [], census: census))
    }

    @Test func theSameWhileTheAppIsHidden() {
        let listed = [facts(4, minimized: false), facts(2, minimized: false)]
        #expect(WindowReconciler.tabsBehind(listed, census: census, appIsHidden: true) == [WindowID(2)])
    }
}
