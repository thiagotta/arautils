import CoreGraphics
import Testing
@testable import SwitcherCore

private func window(_ id: UInt32, pid: Int32 = 1, title: String = "Doc", subrole: String? = "AXStandardWindow",
                    role: String = "AXWindow", size: CGSize = CGSize(width: 800, height: 600),
                    minimized: Bool = false) -> WindowFacts {
    WindowFacts(id: WindowID(id), pid: pid, role: role, subrole: subrole, title: title, size: size, isMinimized: minimized)
}

private func ids(_ catalog: WindowCatalog) -> [UInt32] { catalog.ordered.map(\.id.raw) }

@Suite struct WindowAdmissionTests {
    @Test func standardWindowIsAdmitted() {
        #expect(WindowAdmission.admits(window(1)))
    }

    @Test func floatingPaletteIsRejected() {
        #expect(!WindowAdmission.admits(window(1, subrole: "AXFloatingWindow")))
        #expect(!WindowAdmission.admits(window(1, subrole: "AXSystemDialog")))
        #expect(!WindowAdmission.admits(window(1, subrole: nil)))
    }

    @Test func dialogNeedsATitle() {
        #expect(WindowAdmission.admits(window(1, title: "Save", subrole: "AXDialog")))
        #expect(!WindowAdmission.admits(window(1, title: "  ", subrole: "AXDialog")))
    }

    @Test func tinyWindowIsRejectedUnlessMinimized() {
        #expect(!WindowAdmission.admits(window(1, size: CGSize(width: 99, height: 400))))
        #expect(!WindowAdmission.admits(window(1, size: CGSize(width: 400, height: 49))))
        #expect(WindowAdmission.admits(window(1, size: .zero, minimized: true)))
    }

    @Test func nonWindowRoleIsRejected() {
        #expect(!WindowAdmission.admits(window(1, role: "AXSheet")))
    }
}

@Suite struct WindowCatalogTests {
    private func catalog(_ windows: [WindowFacts], pid: Int32 = 1, app: String = "App") -> WindowCatalog {
        var catalog = WindowCatalog()
        catalog.apply(.appUpdated(AppFacts(pid: pid, name: app)))
        catalog.apply(.appScanned(pid: pid, .answered(windows)))
        return catalog
    }

    @Test func listsAdmittedWindowsWithAppName() {
        let catalog = catalog([window(1, title: "Report"), window(2, subrole: "AXFloatingWindow")], app: "Pages")
        #expect(catalog.ordered.count == 1)
        #expect(catalog.ordered[0].title == "Report")
        #expect(catalog.ordered[0].appName == "Pages")
    }

    @Test func windowsOfUnknownAppsAreNotListed() {
        var catalog = WindowCatalog()
        catalog.apply(.appScanned(pid: 9, .answered([window(1, pid: 9)])))
        #expect(catalog.ordered.isEmpty)
    }

    @Test func focusMovesAWindowToTheFront() {
        var catalog = catalog([window(1), window(2), window(3)])
        catalog.apply(.windowFocused(WindowID(1)))
        catalog.apply(.windowFocused(WindowID(2)))
        catalog.apply(.windowFocused(WindowID(3)))
        #expect(ids(catalog) == [3, 2, 1])
        catalog.apply(.windowFocused(WindowID(2)))
        #expect(ids(catalog) == [2, 3, 1])
        #expect(catalog.firstHasFocus)
    }

    @Test func closingTheFrontWindowPromotesTheNext() {
        var catalog = catalog([window(1), window(2), window(3)])
        for id in [3, 2, 1] as [UInt32] { catalog.apply(.windowFocused(WindowID(id))) }
        #expect(ids(catalog) == [1, 2, 3])
        catalog.apply(.appScanned(pid: 1, .answered([window(2), window(3)])))
        #expect(ids(catalog) == [2, 3])
        #expect(catalog.focusedWindow == nil)
        #expect(!catalog.firstHasFocus)
    }

    @Test func neverFocusedWindowsFollowScreenOrderThenDiscovery() {
        var catalog = catalog([window(1), window(2), window(3), window(4)])
        catalog.apply(.seedOrder([WindowID(3), WindowID(1)]))
        #expect(ids(catalog) == [3, 1, 2, 4])
        catalog.apply(.windowFocused(WindowID(4)))
        #expect(ids(catalog) == [4, 3, 1, 2])
    }

    @Test func noAnswerKeepsKnownWindows() {
        var catalog = catalog([window(1), window(2)])
        let changed = catalog.apply(.appScanned(pid: 1, .noAnswer))
        #expect(!changed)
        #expect(ids(catalog) == [1, 2])
    }

    @Test func anEmptyAnswerRemovesWindows() {
        var catalog = catalog([window(1), window(2)])
        catalog.apply(.appScanned(pid: 1, .answered([])))
        #expect(catalog.ordered.isEmpty)
    }

    @Test func quittingAnAppRemovesItsWindows() {
        var catalog = catalog([window(1), window(2)])
        catalog.apply(.appUpdated(AppFacts(pid: 2, name: "Other")))
        catalog.apply(.appScanned(pid: 2, .answered([window(3, pid: 2)])))
        catalog.apply(.appRemoved(pid: 1))
        #expect(ids(catalog) == [3])
    }

    @Test func minimizedAndHiddenStatesAreTracked() {
        var catalog = catalog([window(1, minimized: true), window(2)])
        #expect(catalog.ordered.first { $0.id.raw == 1 }?.state == .minimized)
        catalog.apply(.appUpdated(AppFacts(pid: 1, name: "App", isHidden: true)))
        #expect(catalog.ordered.first { $0.id.raw == 2 }?.state == .hidden)
        #expect(catalog.ordered.count == 2)
    }

    @Test func retitlingUpdatesTheWindowWithoutReordering() {
        var catalog = catalog([window(1, title: "Old"), window(2)])
        catalog.apply(.windowFocused(WindowID(2)))
        let changed = catalog.apply(.appScanned(pid: 1, .answered([window(1, title: "New"), window(2)])))
        #expect(changed)
        #expect(ids(catalog) == [2, 1])
        #expect(catalog.ordered[1].title == "New")
    }

    @Test func focusLeavingTheCatalogKeepsOrder() {
        var catalog = catalog([window(1), window(2)])
        catalog.apply(.windowFocused(WindowID(2)))
        catalog.apply(.focusLeftCatalog)
        #expect(ids(catalog) == [2, 1])
        #expect(catalog.focusedWindow == nil)
        #expect(!catalog.firstHasFocus)
    }

    @Test func focusReportedBeforeTheWindowIsScannedIsRemembered() {
        var catalog = catalog([window(1)])
        catalog.apply(.windowFocused(WindowID(2)))
        catalog.apply(.appScanned(pid: 1, .answered([window(1), window(2)])))
        #expect(ids(catalog) == [2, 1])
        #expect(catalog.focusedWindow == WindowID(2))
    }

    @Test func untitledWindowUsesTheAppNameAsItsLabel() {
        let catalog = catalog([window(1, title: "")], app: "Preview")
        #expect(catalog.ordered[0].displayTitle == "Preview")
    }

    @Test func unchangedScanReportsNoChange() {
        var catalog = catalog([window(1)])
        let changed = catalog.apply(.appScanned(pid: 1, .answered([window(1)])))
        #expect(!changed)
    }
}

@Suite struct SelectionAnnouncementTests {
    @Test func includesAppTitleStateAndPosition() {
        let snapshot = WindowSnapshot(id: WindowID(1), pid: 1, appName: "Notes", title: "Shopping", isMinimized: true)
        #expect(SelectionAnnouncement.text(for: snapshot, position: 2, total: 5) == "Notes, Shopping, Minimized, 2 of 5")
    }

    @Test func doesNotRepeatTheAppNameForUntitledWindows() {
        let snapshot = WindowSnapshot(id: WindowID(1), pid: 1, appName: "Finder", title: "")
        #expect(SelectionAnnouncement.text(for: snapshot, position: 1, total: 1) == "Finder, 1 of 1")
    }
}

@Suite struct AppsWithoutWindowsInCatalogTests {
    private func catalog(_ pids: Int32...) -> WindowCatalog {
        var catalog = WindowCatalog()
        for pid in pids { catalog.apply(.appUpdated(AppFacts(pid: pid, name: "App \(pid)"))) }
        return catalog
    }

    private func pids(_ catalog: WindowCatalog) -> [Int32] { catalog.appsWithoutWindows.map(\.pid) }

    @Test func onlyAnAnswerMakesAnAppOneWithoutWindows() {
        var catalog = catalog(1, 2, 3)
        #expect(pids(catalog) == [], "not asked yet")
        let changed = catalog.apply(.appScanned(pid: 1, .answered([])))
        #expect(changed)
        catalog.apply(.appScanned(pid: 2, .noAnswer))
        catalog.apply(.appScanned(pid: 3, .answered([], undescribed: [WindowID(9): []])))
        #expect(pids(catalog) == [1])
        #expect(catalog.appsWithoutWindows[0].isApp && catalog.ordered.isEmpty)
    }

    @Test func anIncompleteAnswerDoesNot() {
        var catalog = catalog(1)
        catalog.apply(.appScanned(pid: 1, .answered([], isComplete: false)))
        #expect(pids(catalog) == [])
        catalog.apply(.appScanned(pid: 1, .answered([])))
        catalog.apply(.appScanned(pid: 1, .answered([], isComplete: false)))
        #expect(pids(catalog) == [1], "nor does it take back a complete one")
    }

    @Test func itFollowsTheWindows() {
        var catalog = catalog(1)
        catalog.apply(.appScanned(pid: 1, .answered([window(5)])))
        #expect(pids(catalog) == [])
        catalog.apply(.appScanned(pid: 1, .answered([])))
        #expect(pids(catalog) == [1])
        catalog.apply(.appScanned(pid: 1, .noAnswer))
        #expect(pids(catalog) == [1], "no answer changes nothing")
        let changed = catalog.apply(.appRemoved(pid: 1))
        #expect(changed && pids(catalog) == [] && !catalog.isRunning(1))
    }

    @Test func theOneUsedLastComesFirst() {
        var catalog = catalog(1, 2, 3)
        for pid: Int32 in 1...3 { catalog.apply(.appScanned(pid: pid, .answered([]))) }
        #expect(pids(catalog) == [1, 2, 3])
        catalog.apply(.appActivated(pid: 3))
        catalog.apply(.appActivated(pid: 2))
        #expect(pids(catalog) == [2, 3, 1])
    }
}

