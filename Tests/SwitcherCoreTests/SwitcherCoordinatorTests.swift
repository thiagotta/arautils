import AraCore
import CoreGraphics
import Foundation
import Testing
@testable import SwitcherCore

@MainActor private final class FakeCatalog: CatalogProviding {
    var orderedWindows: [WindowSnapshot] = []
    var focusedWindow: WindowID?
    var frontmostApp: Int32?
    var appsWithoutWindows: [WindowSnapshot] = []
    /// Apps that run although they are in neither list.
    var running: Set<Int32> = []
    func isRunning(_ pid: Int32) -> Bool { running.contains(pid) || appsWithoutWindows.contains { $0.pid == pid } }
    var refreshRequests = 0
    func requestRefresh() { refreshRequests += 1 }
}

@MainActor private final class FakePresenter: SwitcherPresenting {
    var log: [String] = []
    var presentedThumbnails: [WindowID: CGImage]?
    var rowTargets: [Int: Int] = [:]
    func present(items: [WindowSnapshot], selection: Int?, thumbnails: [WindowID: CGImage]?) {
        presentedThumbnails = thumbnails
        log.append("present \(items.map(\.id.raw)) sel=\(selection.map(String.init) ?? "nil")")
    }
    func setThumbnail(_ image: CGImage, for window: WindowID) { log.append("thumbnail \(window.raw)") }
    func index(from index: Int, movingRows delta: Int) -> Int? { rowTargets[index * 10 + delta] }
    func select(_ index: Int) { log.append("select \(index)") }
    func remove(at index: Int, selection: Int?) { log.append("remove \(index) sel=\(selection.map(String.init) ?? "nil")") }
    func update(_ window: WindowSnapshot, at index: Int) { log.append("update \(index) \(window.state.map { "\($0)" } ?? "normal")") }
    func setArmed(_ isArmed: Bool) { log.append(isArmed ? "armed" : "disarmed") }
    func dismiss() { log.append("dismiss") }
    func beginSearch(held: Modifiers, includesTabs: Bool) { log.append("search \(held.symbols)\(includesTabs ? " tabs" : "")") }
    func show(_ results: SearchResults, selection: Int?, afterRemoval: Bool) {
        let found = results.windows.map { "\($0.window.id.raw)" } + results.tabs.map { "\"\($0.tab.title)\"" }
        log.append("show [\(found.joined(separator: ", "))] sel=\(selection.map(String.init) ?? "nil")\(afterRemoval ? " removed" : "")")
    }
    func offerTabs(of browsers: [String]) { log.append("offer \(browsers)") }
    var badges: [[Int32: String]] = []
    func setBadges(_ badges: [Int32: String]) { self.badges.append(badges) }
}

@MainActor private final class FakeBadges: BadgeProviding {
    var badges: [Int32: String] = [:]
    var deliver: (@MainActor ([Int32: String]) -> Void)?
    func refresh(_ deliver: @escaping @MainActor ([Int32: String]) -> Void) { self.deliver = deliver }
}

@MainActor private final class FakeFiles: FileOpening {
    var opened: [String] = []
    func open(_ files: [URL], in app: Int32) { opened.append("\(files.map(\.lastPathComponent)) in \(app)") }
}

@MainActor private final class FakeThumbnails: ThumbnailProviding {
    var isEnabled = true
    var cache: [WindowID: CGImage] = [:]
    var requested: [[UInt32]] = []
    var cancels = 0
    var pruned: [Set<WindowID>] = []
    var deliver: (@MainActor (WindowID, CGImage) -> Void)?
    func cached(for window: WindowID) -> CGImage? { cache[window] }
    func refresh(_ windows: [WindowSnapshot], maxPixelHeight: Int, deliver: @escaping @MainActor (WindowID, CGImage) -> Void) {
        requested.append(windows.map(\.id.raw))
        self.deliver = deliver
    }
    func cancelRefresh() { cancels += 1 }
    func prune(keeping alive: Set<WindowID>) { pruned.append(alive) }

    static func image() -> CGImage {
        let context = CGContext(
            data: nil, width: 2, height: 2, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        return context.makeImage()!
    }
}

@MainActor private final class FakeFocuser: WindowFocusing {
    var focused: [UInt32] = []
    func focus(_ window: WindowSnapshot) { focused.append(window.id.raw) }
}

@MainActor private final class FakeActions: WindowActing {
    var performed: [String] = []
    var accepts = true
    /// Keeps completions for the test to call later.
    var holdsBack = false
    var pending: [@MainActor (Bool) -> Void] = []
    func perform(_ action: WindowAction, on window: WindowSnapshot, completion: @escaping @MainActor (Bool) -> Void) {
        performed.append("\(action) \(window.id.raw)")
        if holdsBack { pending.append(completion) } else { completion(accepts) }
    }
}

@MainActor private final class FakeArranger: WindowArranging {
    var arranged: [String] = []
    var accepts = true
    func arrange(_ arrow: Arrow, otherScreen: Bool, window: WindowSnapshot, completion: @escaping @MainActor (Bool) -> Void) {
        arranged.append("\(arrow)\(otherScreen ? "⇧" : "") \(window.id.raw)")
        completion(accepts)
    }
}

@MainActor private final class FakeTabs: BrowserTabProviding {
    var asked: [[UInt32]] = []
    var cancels = 0
    var opened: [String] = []
    var deliver: (@MainActor (Int32, [BrowserTab]) -> Void)?
    var undecided: (@MainActor ([String]) -> Void)?
    func load(
        _ windows: [WindowSnapshot], deliver: @escaping @MainActor (Int32, [BrowserTab]) -> Void,
        undecided: @escaping @MainActor ([String]) -> Void
    ) {
        asked.append(windows.map(\.id.raw))
        self.deliver = deliver
        self.undecided = undecided
    }
    func cancelLoading() { cancels += 1 }
    func open(_ tab: BrowserTab, raisesWindow: Bool) { opened.append(tab.title + (raisesWindow ? " raised" : "")) }

    static func tab(_ title: String, _ address: String = "x.org", window: UInt32?, pid: Int32 = 1, at position: Int = 2) -> BrowserTab {
        BrowserTab(
            pid: pid, browserName: "Safari", bundleID: "com.apple.Safari", browserWindow: .number(Int32(window ?? 0)),
            window: window.map(WindowID.init), position: position, title: title, address: address
        )
    }
}

@MainActor private final class FakeInput: SessionInput {
    var isHoldDown = true
    var began = 0
    var ended = 0
    var scope: SwitcherScope?
    func sessionDidBegin(_ scope: SwitcherScope) {
        began += 1
        self.scope = scope
    }
    func sessionDidEnd() { ended += 1 }
    var searches = 0
    func searchDidBegin() -> Modifiers {
        searches += 1
        return isHoldDown ? .option : []
    }
}

@MainActor final class FakeScheduler: Scheduling {
    final class Job: Cancellable {
        var fireAt: TimeInterval
        let interval: TimeInterval?
        let action: @MainActor () -> Void
        var cancelled = false
        init(fireAt: TimeInterval, interval: TimeInterval?, action: @escaping @MainActor () -> Void) {
            self.fireAt = fireAt
            self.interval = interval
            self.action = action
        }
        func cancel() { cancelled = true }
    }

    var now: TimeInterval = 100
    private var jobs: [Job] = []

    func after(_ delay: TimeInterval, _ action: @escaping @MainActor () -> Void) -> Cancellable {
        let job = Job(fireAt: now + delay, interval: nil, action: action)
        jobs.append(job)
        return job
    }

    func every(_ interval: TimeInterval, _ action: @escaping @MainActor () -> Void) -> Cancellable {
        let job = Job(fireAt: now + interval, interval: interval, action: action)
        jobs.append(job)
        return job
    }

    /// Moves time forward, firing due jobs in order.
    func advance(by seconds: TimeInterval) {
        let end = now + seconds
        while let next = jobs.filter({ !$0.cancelled && $0.fireAt <= end + 1e-9 }).min(by: { $0.fireAt < $1.fireAt }) {
            now = max(now, next.fireAt)
            if let interval = next.interval { next.fireAt += interval } else { next.cancelled = true }
            next.action()
        }
        now = end
    }

    var pendingCount: Int { jobs.filter { !$0.cancelled }.count }
}

@MainActor private final class FakeScreens: ScreenLocating {
    var here: Set<WindowID>?
    var asked = 0
    func windowsOnActiveScreen(among windows: [WindowID]) -> Set<WindowID>? {
        asked += 1
        return here
    }
}

@MainActor private struct Harness {
    let screens = FakeScreens()
    let catalog = FakeCatalog()
    let presenter = FakePresenter()
    let focuser = FakeFocuser()
    let input = FakeInput()
    let scheduler = FakeScheduler()
    let thumbnails = FakeThumbnails()
    let actions = FakeActions()
    let tabs = FakeTabs()
    let badges = FakeBadges()
    let files = FakeFiles()
    let arranger = FakeArranger()
    let coordinator: SwitcherCoordinator

    init(windows: [UInt32] = [1, 2, 3], focused: UInt32? = 1, thumbnailsEnabled: Bool = false) {
        thumbnails.isEnabled = thumbnailsEnabled
        catalog.orderedWindows = windows.map { WindowSnapshot(id: WindowID($0), pid: 1, appName: "App", title: "W\($0)") }
        catalog.focusedWindow = focused.map(WindowID.init)
        coordinator = SwitcherCoordinator(
            catalog: catalog, presenter: presenter, focuser: focuser, input: input, scheduler: scheduler,
            thumbnails: thumbnails, actions: actions, screens: screens, tabs: tabs, badges: badges, files: files,
            arranger: arranger
        )
    }

    func release() { coordinator.holdChanged(isDown: false) }

    func close(_ id: UInt32) {
        catalog.orderedWindows.removeAll { $0.id.raw == id }
        coordinator.catalogDidChange()
    }

    /// Opens a session and lets the show delay pass.
    func show() {
        coordinator.trigger(.forward)
        scheduler.advance(by: 0.1)
    }
}

@MainActor @Suite struct SwitcherCoordinatorTests {
    @Test func holdCycleAndReleaseSwitchesToTheSelection() {
        let h = Harness()
        h.coordinator.trigger(.forward)
        #expect(h.input.began == 1)
        #expect(h.presenter.log.isEmpty, "nothing is shown before the delay")
        h.scheduler.advance(by: 0.1)
        h.coordinator.trigger(.forward)
        h.input.isHoldDown = false
        h.coordinator.holdChanged(isDown: false)
        #expect(h.presenter.log == ["present [1, 2, 3] sel=1", "select 2", "dismiss"])
        #expect(h.focuser.focused == [3])
        #expect(h.input.ended == 1)
        #expect(h.scheduler.pendingCount == 0, "timers are cancelled when the session ends")
        #expect(!h.coordinator.isSessionOpen)
    }

    @Test func quickTapSwitchesWithoutShowingThePanel() {
        let h = Harness()
        h.coordinator.trigger(.forward)
        h.scheduler.advance(by: 0.04)
        h.coordinator.holdChanged(isDown: false)
        h.scheduler.advance(by: 1)
        #expect(h.presenter.log == ["dismiss"])
        #expect(h.focuser.focused == [2])
    }

    @Test func releaseBeforeTheHandlerRanIsCaught() {
        let h = Harness()
        h.input.isHoldDown = false // released before the hotkey event was processed
        h.coordinator.trigger(.forward)
        #expect(h.focuser.focused == [2])
        #expect(!h.coordinator.isSessionOpen)
    }

    @Test func aDroppedReleaseEventIsCaughtByPolling() {
        let h = Harness()
        h.coordinator.trigger(.forward)
        h.scheduler.advance(by: 0.2)
        h.input.isHoldDown = false // no holdChanged call: the event was lost
        h.scheduler.advance(by: 0.05)
        #expect(h.focuser.focused == [2])
        #expect(!h.coordinator.isSessionOpen)
    }

    @Test func escapeCancelsWithoutSwitching() {
        let h = Harness()
        h.coordinator.trigger(.forward)
        h.scheduler.advance(by: 0.1)
        h.coordinator.cancel()
        h.coordinator.holdChanged(isDown: false)
        #expect(h.presenter.log == ["present [1, 2, 3] sel=1", "dismiss"])
        #expect(h.focuser.focused.isEmpty)
        #expect(h.input.ended == 1)
    }

    @Test func showDelayIsMeasuredFromTheKeyPress() {
        let h = Harness()
        h.coordinator.trigger(.forward, pressedAt: h.scheduler.now - 0.07)
        h.scheduler.advance(by: 0.031)
        #expect(h.presenter.log == ["present [1, 2, 3] sel=1"])
    }

    @Test func theListIsFixedDuringASession() {
        let h = Harness()
        h.coordinator.trigger(.forward)
        h.scheduler.advance(by: 0.1)
        h.catalog.orderedWindows.reverse()
        h.catalog.orderedWindows.append(WindowSnapshot(id: WindowID(9), pid: 1, appName: "App", title: "New"))
        h.coordinator.catalogDidChange()
        h.coordinator.holdChanged(isDown: false)
        #expect(h.presenter.log == ["present [1, 2, 3] sel=1", "dismiss"])
        #expect(h.focuser.focused == [2])
    }

    @Test func aWindowThatClosesIsRemovedFromTheSession() {
        let h = Harness()
        h.coordinator.trigger(.forward) // 2 selected
        h.scheduler.advance(by: 0.1)
        h.catalog.orderedWindows.removeAll { $0.id.raw == 2 }
        h.coordinator.catalogDidChange()
        h.coordinator.holdChanged(isDown: false)
        #expect(h.presenter.log == ["present [1, 2, 3] sel=1", "remove 1 sel=1", "dismiss"])
        #expect(h.focuser.focused == [3])
    }

    @Test func summonFromAnUnlistedWindowSelectsTheMostRecentWindow() {
        let h = Harness(focused: nil)
        h.coordinator.trigger(.forward)
        h.coordinator.holdChanged(isDown: false)
        #expect(h.focuser.focused == [1])
    }

    @Test func committingToTheFocusedWindowChangesNothing() {
        let h = Harness(windows: [1])
        h.coordinator.trigger(.forward)
        h.coordinator.holdChanged(isDown: false)
        #expect(h.focuser.focused.isEmpty)
        #expect(h.input.ended == 1)
    }

    @Test func emptyCatalogShowsTheEmptyStateAndReleasesCleanly() {
        let h = Harness(windows: [], focused: nil)
        h.coordinator.trigger(.forward)
        h.scheduler.advance(by: 0.1)
        h.coordinator.holdChanged(isDown: false)
        #expect(h.presenter.log == ["present [] sel=nil", "dismiss"])
        #expect(h.focuser.focused.isEmpty)
    }

    @Test func everySummonNudgesTheCatalogOnce() {
        let h = Harness()
        h.coordinator.trigger(.forward)
        h.coordinator.trigger(.forward)
        #expect(h.catalog.refreshRequests == 1)
    }

    @Test func backwardSummonAndArrowKeys() {
        let h = Harness()
        h.coordinator.trigger(.backward)
        h.scheduler.advance(by: 0.1)
        h.coordinator.move(.backward)
        h.coordinator.holdChanged(isDown: false)
        #expect(h.presenter.log == ["present [1, 2, 3] sel=2", "select 1", "dismiss"])
        #expect(h.focuser.focused == [2])
    }

    // MARK: Pointer

    @Test func hoverSelectsAndReleaseSwitchesToTheHoveredWindow() {
        let h = Harness()
        h.show()
        h.coordinator.pointerMoved(over: 2)
        h.coordinator.pointerMoved(over: 2)
        h.input.isHoldDown = false
        h.coordinator.holdChanged(isDown: false)
        #expect(h.presenter.log == ["present [1, 2, 3] sel=1", "select 2", "dismiss"])
        #expect(h.focuser.focused == [3])
    }

    @Test func clickSwitchesAtOnceEvenWhileTheModifierIsHeld() {
        let h = Harness()
        h.show()
        h.coordinator.pointerActivated(2)
        #expect(h.focuser.focused == [3])
        #expect(h.presenter.log.last == "dismiss")
        #expect(!h.coordinator.isSessionOpen)
        #expect(h.input.ended == 1)
    }

    @Test func clickOutsideCancelsWithoutSwitching() {
        let h = Harness()
        h.show()
        h.coordinator.pointerClickedOutside()
        #expect(h.focuser.focused.isEmpty)
        #expect(!h.coordinator.isSessionOpen)
    }

    @Test func pointerIsIgnoredBeforeThePanelIsShown() {
        let h = Harness()
        h.coordinator.trigger(.forward)
        h.coordinator.pointerMoved(over: 2)
        h.coordinator.pointerActivated(2)
        h.coordinator.pointerClickedOutside()
        #expect(h.coordinator.isSessionOpen)
        #expect(h.focuser.focused.isEmpty)
        h.scheduler.advance(by: 0.1)
        #expect(h.presenter.log == ["present [1, 2, 3] sel=1"])
    }

    @Test func outOfRangePointerIndexesAreIgnored() {
        let h = Harness()
        h.show()
        h.coordinator.pointerMoved(over: 7)
        h.coordinator.pointerActivated(-1)
        #expect(h.presenter.log == ["present [1, 2, 3] sel=1"])
        #expect(h.coordinator.isSessionOpen)
    }

    // MARK: Rows

    @Test func rowKeysAskThePresenterForTheTarget() {
        let h = Harness()
        h.show()
        h.presenter.rowTargets[1 * 10 + 1] = 2
        h.coordinator.moveRows(1)
        h.coordinator.moveRows(1) // no row below index 2
        #expect(h.presenter.log == ["present [1, 2, 3] sel=1", "select 2"])
    }

    @Test func rowKeysDoNothingBeforeThePanelIsShown() {
        let h = Harness()
        h.presenter.rowTargets[1 * 10 + 1] = 2
        h.coordinator.trigger(.forward)
        h.coordinator.moveRows(1)
        h.scheduler.advance(by: 0.1)
        #expect(h.presenter.log == ["present [1, 2, 3] sel=1"])
    }

    // MARK: Thumbnails

    @Test func cachedThumbnailsArriveWithThePanelAndARefreshStartsNearestFirst() {
        let h = Harness(windows: [1, 2, 3, 4, 5], thumbnailsEnabled: true)
        h.thumbnails.cache[WindowID(3)] = FakeThumbnails.image()
        h.coordinator.trigger(.backward) // selects index 4
        h.scheduler.advance(by: 0.1)
        #expect(h.presenter.presentedThumbnails?.keys.map(\.raw) == [3])
        #expect(h.thumbnails.requested == [[5, 4, 3, 2, 1]])
    }

    @Test func nothingIsCapturedWhenThumbnailsAreOff() {
        let h = Harness()
        h.thumbnails.cache[WindowID(2)] = FakeThumbnails.image()
        h.show()
        #expect(h.presenter.presentedThumbnails == nil)
        #expect(h.thumbnails.requested.isEmpty)
    }

    @Test func quickTapCapturesNothing() {
        let h = Harness(thumbnailsEnabled: true)
        h.coordinator.trigger(.forward)
        h.scheduler.advance(by: 0.04)
        h.coordinator.holdChanged(isDown: false)
        #expect(h.thumbnails.requested.isEmpty)
        #expect(h.focuser.focused == [2])
    }

    @Test func minimisedAndHiddenWindowsAreNotCaptured() {
        let h = Harness(thumbnailsEnabled: true)
        h.catalog.orderedWindows[1].isMinimized = true
        h.catalog.orderedWindows[2].isAppHidden = true
        h.show()
        #expect(h.thumbnails.requested == [[1]])
    }

    @Test func windowsOnOtherSpacesAreNotCapturedButKeepTheirPicture() {
        let h = Harness(thumbnailsEnabled: true)
        h.catalog.orderedWindows[2].otherSpace = .desktop(2)
        h.thumbnails.cache[WindowID(3)] = FakeThumbnails.image()
        h.show()
        #expect(h.thumbnails.requested == [[2, 1]])
        #expect(h.presenter.presentedThumbnails?.keys.map(\.raw) == [3])
    }

    // MARK: Settings

    @Test func theActiveAppsShortcutOffersItsWindowsOnly() {
        let h = Harness(windows: [1, 2, 3, 4])
        h.catalog.orderedWindows[1].pid = 2
        h.catalog.orderedWindows[1].bundleID = "b"
        h.catalog.frontmostApp = 1
        h.coordinator.trigger(.forward, scope: .activeApp)
        h.scheduler.advance(by: 0.1)
        #expect(h.presenter.log.last == "present [1, 3, 4] sel=1")
        #expect(h.input.scope == .activeApp)
        // The other shortcuts change nothing while it is open.
        h.coordinator.trigger(.forward, scope: .allWindows)
        #expect(h.presenter.log.last == "present [1, 3, 4] sel=1")
        h.coordinator.trigger(.forward, scope: .activeApp)
        #expect(h.presenter.log.last == "select 2")
        h.release()
        #expect(h.focuser.focused == [4])
        h.show()
        #expect(h.presenter.log.last == "present [1, 2, 3, 4] sel=1" && h.input.scope == .allWindows)
        #expect(h.screens.asked == 0, "positions are asked for only when they matter")
    }

    @Test func theScreensShortcutOffersWhatIsOnThatScreen() {
        let h = Harness(windows: [1, 2, 3, 4])
        h.screens.here = [WindowID(1), WindowID(4)]
        h.coordinator.trigger(.forward, scope: .screen)
        h.scheduler.advance(by: 0.1)
        #expect(h.presenter.log.last == "present [1, 4] sel=1")
        h.release()
        h.screens.here = nil
        h.coordinator.trigger(.forward, scope: .screen)
        h.scheduler.advance(by: 0.1)
        #expect(h.presenter.log.last == "present [1, 2, 3, 4] sel=1", "not known means all")
    }

    @Test func leftOutWindowsAreNotOfferedButOnesMinimisedInTheSessionStay() {
        let h = Harness(windows: [1, 2, 3, 4])
        h.catalog.orderedWindows[1].isMinimized = true
        h.coordinator.configuration.filter.showsMinimized = false
        h.show()
        #expect(h.presenter.log.last == "present [1, 3, 4] sel=1")
        h.coordinator.act(.minimize)
        h.catalog.orderedWindows[2].isMinimized = true
        h.coordinator.catalogDidChange()
        #expect(h.presenter.log.last == "update 1 minimized")
        h.release()
        h.show()
        #expect(h.presenter.log.last == "present [1, 4] sel=1")
    }

    @Test func everythingLeftOutShowsTheEmptyState() {
        let h = Harness()
        for index in 0..<3 { h.catalog.orderedWindows[index].isAppHidden = true }
        h.coordinator.configuration.filter.showsHiddenApps = false
        h.show()
        #expect(h.presenter.log.last == "present [] sel=nil")
        h.release()
        #expect(h.focuser.focused.isEmpty)
    }

    @Test func withoutDelayThePanelAppearsAtOnce() {
        let h = Harness()
        h.coordinator.configuration.showDelay = 0
        h.coordinator.trigger(.forward)
        h.scheduler.advance(by: 0.001)
        #expect(h.presenter.log.last == "present [1, 2, 3] sel=1")
    }

    // MARK: Shift alone

    @Test func shiftAloneStepsBackAtOnce() {
        let h = Harness(windows: [1, 2, 3, 4])
        h.show()
        h.coordinator.stepBack()
        #expect(h.presenter.log.last == "select 0")
        h.coordinator.stepBack()
        #expect(h.presenter.log.last == "select 3", "each press is a step, wrapping around")
        h.release()
        #expect(h.focuser.focused == [4])
    }

    @Test func shiftTabInOneGoIsOneStep() {
        let h = Harness(windows: [1, 2, 3, 4])
        h.show()
        h.coordinator.move(.backward)
        h.coordinator.stepBack()
        h.scheduler.advance(by: 0.1)
        h.coordinator.trigger(.backward)
        #expect(h.presenter.log.last == "select 3")
        h.coordinator.trigger(.backward)
        #expect(h.presenter.log.last == "select 2", "only the first ⇥ belongs to ⇧")
    }

    @Test func shiftReportedJustAfterTabIsTheSameStep() {
        let h = Harness(windows: [1, 2, 3, 4])
        h.show()
        h.coordinator.trigger(.backward)
        h.scheduler.advance(by: 0.01)
        h.coordinator.stepBack()
        #expect(h.presenter.log.last == "select 0")
    }

    @Test func aTabAfterAPauseIsAStepOfItsOwn() {
        let h = Harness(windows: [1, 2, 3, 4])
        h.show()
        h.coordinator.stepBack()
        h.scheduler.advance(by: 0.5)
        h.coordinator.trigger(.backward)
        #expect(h.presenter.log.last == "select 3")
    }

    @Test func aTabForwardInBetweenEndsTheShiftStep() {
        let h = Harness(windows: [1, 2, 3, 4])
        h.show()
        h.coordinator.stepBack()
        h.coordinator.trigger(.forward)
        h.coordinator.trigger(.backward)
        #expect(h.presenter.log.last == "select 0", "back, forward, back")
    }

    @Test func shiftDoesNothingBeforeThePanelShows() {
        let h = Harness(windows: [1, 2, 3, 4])
        h.coordinator.trigger(.forward)
        h.coordinator.stepBack()
        h.release()
        #expect(h.focuser.focused == [2])
    }

    @Test func shiftAfterAnActionChoosesAWindow() {
        let h = Harness(windows: [1, 2, 3, 4])
        h.show()
        h.coordinator.act(.minimize)
        h.coordinator.stepBack()
        #expect(h.presenter.log.suffix(2) == ["select 0", "armed"])
    }

    // MARK: Window actions

    @Test func closingRemovesTheTileAndReleaseStaysPut() {
        let h = Harness()
        h.show()
        h.coordinator.act(.close)
        #expect(h.actions.performed == ["close 2"])
        h.close(2)
        #expect(h.presenter.log.suffix(2) == ["disarmed", "remove 1 sel=1"])
        h.scheduler.advance(by: 2)
        #expect(h.presenter.log.last == "remove 1 sel=1", "a closed window does not arm its neighbour")
        h.release()
        #expect(h.focuser.focused.isEmpty)
    }

    @Test func aWindowThatStaysCanBeSwitchedToAfterASecond() {
        let h = Harness()
        h.show()
        h.coordinator.act(.close)
        h.scheduler.advance(by: 0.9)
        #expect(h.presenter.log.last == "disarmed")
        h.scheduler.advance(by: 0.2)
        #expect(h.presenter.log.last == "armed")
        h.release()
        #expect(h.focuser.focused == [2])
    }

    @Test func anImpatientSecondPressIsNotSentOn() {
        let h = Harness()
        h.show()
        h.coordinator.act(.close)
        h.coordinator.act(.close)
        #expect(h.actions.performed == ["close 2"])
        h.close(2)
        h.coordinator.act(.close)
        #expect(h.actions.performed == ["close 2"], "the next window only just took the ring")
        h.scheduler.advance(by: 0.35)
        h.coordinator.act(.close)
        #expect(h.actions.performed == ["close 2", "close 3"], "by now it is a choice")
    }

    @Test func movingOnAfterACloseAcceptsKeysAtOnce() {
        let h = Harness(windows: [1, 2, 3, 4])
        h.show()
        h.coordinator.act(.close)
        h.close(2)
        h.coordinator.move(.forward)
        h.coordinator.act(.quitApp)
        #expect(h.actions.performed == ["close 2", "quitApp 4"])
    }

    @Test func anotherWindowClosingByItselfDoesNotHoldKeysBack() {
        let h = Harness(windows: [1, 2, 3, 4])
        h.show()
        h.close(4)
        h.coordinator.act(.close)
        #expect(h.actions.performed == ["close 2"])
    }

    @Test func aSlowCloseDoesNotArmTheNextWindow() {
        let h = Harness()
        h.show()
        h.coordinator.act(.close)
        h.scheduler.advance(by: 1.5)
        #expect(h.presenter.log.last == "armed")
        h.close(2)
        #expect(h.presenter.log.last == "disarmed")
        h.release()
        #expect(h.focuser.focused.isEmpty)
    }

    @Test func goingBackToTheFirstWindowAfterAnActionSwitchesToIt() {
        let h = Harness()
        h.show()
        h.coordinator.move(.backward)
        h.coordinator.act(.minimize)
        h.coordinator.move(.forward)
        h.coordinator.move(.backward)
        h.release()
        #expect(h.focuser.focused == [1])
    }

    @Test func aLateRefusalOfAnEarlierRequestIsIgnored() {
        let h = Harness()
        h.actions.holdsBack = true
        h.show()
        h.coordinator.act(.hideApp)
        h.coordinator.act(.hideApp)
        h.actions.pending[0](false)
        #expect(h.presenter.log.last == "disarmed")
        h.actions.pending[1](false)
        #expect(h.presenter.log.last == "armed")
    }

    @Test func aRefusalDoesNotForgetACloseUnderWay() {
        let h = Harness()
        h.actions.holdsBack = true
        h.show()
        h.coordinator.act(.close)
        h.coordinator.act(.fullscreen)
        h.actions.pending[1](false)
        #expect(h.presenter.log.last == "disarmed")
        h.coordinator.act(.close)
        #expect(h.actions.performed == ["close 2", "fullscreen 2"])
    }

    @Test func runningOutOfPatienceDoesNotUndoALaterAction() {
        for (first, second) in [(WindowAction.quitApp, WindowAction.hideApp), (.close, .minimize)] {
            let h = Harness()
            h.show()
            h.coordinator.act(first)
            h.coordinator.act(second)
            h.scheduler.advance(by: 4)
            #expect(h.presenter.log.last == "disarmed")
            h.release()
            #expect(h.focuser.focused.isEmpty, "\(second) must not be undone by releasing")
        }
    }

    @Test func aRefusedSecondActionLeavesTheFirstItsPatience() {
        let h = Harness()
        h.actions.holdsBack = true
        h.show()
        h.coordinator.act(.close)
        h.coordinator.act(.fullscreen)
        h.actions.pending[1](false)
        #expect(h.presenter.log.last == "disarmed")
        h.scheduler.advance(by: 1.1)
        #expect(h.presenter.log.last == "armed")
    }

    @Test func quittingIsStillPossibleWhileAWindowCloses() {
        let h = Harness()
        h.show()
        h.coordinator.act(.close)
        h.coordinator.act(.quitApp)
        h.coordinator.act(.close)
        h.coordinator.act(.quitApp)
        #expect(h.actions.performed == ["close 2", "quitApp 2"])
    }

    @Test func quittingWaitsForTheWindowsThatAsk() {
        let h = Harness()
        h.show()
        h.coordinator.act(.quitApp)
        h.close(2)
        h.scheduler.advance(by: 2)
        #expect(h.presenter.log.last == "remove 1 sel=1")
        h.scheduler.advance(by: 1.5)
        #expect(h.presenter.log.last == "armed", "window 3 of the same app is still there with its question")
        h.release()
        #expect(h.focuser.focused == [3])
    }

    @Test func aRefusedActionArmsAtOnce() {
        let h = Harness()
        h.actions.accepts = false
        h.show()
        h.coordinator.act(.fullscreen)
        #expect(h.presenter.log.suffix(2) == ["disarmed", "armed"])
    }

    @Test func minimisingUpdatesTheTileAndReleaseLeavesItMinimised() {
        let h = Harness()
        h.show()
        h.coordinator.act(.minimize)
        h.catalog.orderedWindows[1].isMinimized = true
        h.coordinator.catalogDidChange()
        #expect(h.presenter.log.last == "update 1 minimized")
        h.scheduler.advance(by: 5)
        h.release()
        #expect(h.focuser.focused.isEmpty)
    }

    @Test func titlesAndDesktopsStayFixedDuringASession() {
        let h = Harness()
        h.show()
        h.catalog.orderedWindows[1].title = "New title"
        h.catalog.orderedWindows[1].otherSpace = .desktop(2)
        let before = h.presenter.log
        h.coordinator.catalogDidChange()
        #expect(h.presenter.log == before)
    }

    @Test func aStateChangeBeforeThePanelShowsIsIncluded() {
        let h = Harness()
        h.coordinator.trigger(.forward)
        h.catalog.orderedWindows[1].isMinimized = true
        h.coordinator.catalogDidChange()
        #expect(h.presenter.log.isEmpty)
    }

    @Test func endingTheSessionForgetsWhatWasUnderWay() {
        let h = Harness()
        h.show()
        h.coordinator.act(.quitApp)
        h.release()
        h.show()
        let log = h.presenter.log
        h.scheduler.advance(by: 5)
        #expect(h.presenter.log == log)
    }

    @Test func choosingAWindowElsewhereAlwaysSwitchesToIt() {
        let h = Harness(windows: [1], focused: 1)
        h.catalog.orderedWindows[0].otherSpace = .desktop(2)
        h.show()
        h.coordinator.holdChanged(isDown: false)
        #expect(h.focuser.focused == [1])
    }

    @Test func arrivingThumbnailsAreShownInPlace() {
        let h = Harness(thumbnailsEnabled: true)
        h.show()
        h.thumbnails.deliver?(WindowID(2), FakeThumbnails.image())
        #expect(h.presenter.log == ["present [1, 2, 3] sel=1", "thumbnail 2"])
    }

    @Test func lateThumbnailsAreDroppedAndTheRefreshIsCancelledWhenTheSessionEnds() {
        let h = Harness(thumbnailsEnabled: true)
        h.show()
        let firstSession = h.thumbnails.deliver
        h.coordinator.cancel()
        #expect(h.thumbnails.cancels == 1)
        firstSession?(WindowID(2), FakeThumbnails.image())
        #expect(h.presenter.log == ["present [1, 2, 3] sel=1", "dismiss"])

        h.show()
        firstSession?(WindowID(2), FakeThumbnails.image())
        #expect(!h.presenter.log.contains("thumbnail 2"), "a capture from an earlier session is not shown")
    }

    @Test func thumbnailsOfClosedWindowsAreReleased() {
        let h = Harness(thumbnailsEnabled: true)
        h.catalog.orderedWindows.remove(at: 1)
        h.coordinator.catalogDidChange()
        #expect(h.thumbnails.pruned == [[WindowID(1), WindowID(3)]])
    }

    @Test func aThumbnailForAWindowThatClosedMidSessionIsDropped() {
        let h = Harness(thumbnailsEnabled: true)
        h.show()
        h.catalog.orderedWindows.remove(at: 2)
        h.coordinator.catalogDidChange()
        h.thumbnails.deliver?(WindowID(3), FakeThumbnails.image())
        #expect(!h.presenter.log.contains("thumbnail 3"))
    }
}

@MainActor @Suite struct SwitcherSearchTests {
    /// A search in an open switcher; ⌥ is let go.
    private func searching(windows: [UInt32] = [1, 2, 3]) -> Harness {
        let h = Harness(windows: windows)
        h.show()
        h.coordinator.beginSearch()
        h.input.isHoldDown = false
        h.release()
        h.presenter.log = []
        return h
    }

    @Test func searchingOutlivesTheModifier() {
        let h = Harness()
        h.show()
        h.coordinator.beginSearch()
        h.input.isHoldDown = false
        h.release()
        h.scheduler.advance(by: 1)
        #expect(h.presenter.log == ["present [1, 2, 3] sel=1", "search ⌥ tabs"])
        #expect(h.coordinator.isSessionOpen && h.focuser.focused.isEmpty)
        #expect(h.scheduler.pendingCount == 1, "only badges are still looked after")
        h.coordinator.confirm()
        #expect(h.focuser.focused == [2])
        #expect(h.presenter.log.last == "dismiss" && h.input.ended == 1 && h.scheduler.pendingCount == 0)
    }

    @Test func searchingBeforeThePanelShowsIt() {
        let h = Harness()
        h.coordinator.trigger(.forward)
        h.coordinator.beginSearch()
        h.scheduler.advance(by: 1)
        #expect(h.presenter.log == ["present [1, 2, 3] sel=1", "search ⌥ tabs"])
    }

    @Test func searchingFromTheMenuNeedsNoModifier() {
        let h = Harness()
        h.input.isHoldDown = false
        h.coordinator.openSearch()
        h.scheduler.advance(by: 1)
        #expect(h.presenter.log == ["present [1, 2, 3] sel=1", "search  tabs"])
        #expect(h.coordinator.isSessionOpen && h.focuser.focused.isEmpty)
        h.coordinator.cancel()
        #expect(!h.coordinator.isSessionOpen && h.focuser.focused.isEmpty)
    }

    @Test func typingSelectsTheBestAndReturnGoesThere() {
        let h = searching()
        h.coordinator.searchTextChanged("w3")
        h.coordinator.searchTextChanged("w3 ")
        #expect(h.presenter.log == ["show [3] sel=0"], "a space changes nothing")
        h.coordinator.confirm()
        #expect(h.focuser.focused == [3])
    }

    @Test func clearingTheTextBringsBackTheListAndItsSelection() {
        let h = searching()
        h.coordinator.searchTextChanged("w3")
        h.coordinator.searchTextChanged("")
        #expect(h.presenter.log.last == "show [1, 2, 3] sel=1")
    }

    @Test func clearingTheTextComesBackToWhatWasChosenBeforeIt() {
        let h = searching()
        h.coordinator.move(.forward)
        h.coordinator.searchTextChanged("w1")
        h.coordinator.searchTextChanged("")
        #expect(h.presenter.log.last == "show [1, 2, 3] sel=2")
    }

    @Test func tabsThatMayBelongToAWindowLeftOutAreNotFound() {
        let h = Harness()
        h.catalog.orderedWindows[2].isMinimized = true
        h.coordinator.configuration.filter.showsMinimized = false
        h.show()
        h.coordinator.beginSearch()
        h.tabs.deliver?(1, [FakeTabs.tab("News", window: nil)])
        h.coordinator.searchTextChanged("news")
        #expect(h.presenter.log.last == "show [] sel=nil")
    }

    @Test func nothingFoundAndReturnDoesNothing() {
        let h = searching()
        h.coordinator.searchTextChanged("zzz")
        h.coordinator.confirm()
        #expect(h.presenter.log == ["show [] sel=nil"] && h.coordinator.isSessionOpen)
        h.coordinator.searchTextChanged("w")
        #expect(h.presenter.log.last == "show [1, 2, 3] sel=0")
    }

    @Test func rowsThenNeighboursAndTheShortcutSteps() {
        let h = searching()
        h.presenter.rowTargets[1 * 10 + 1] = 2
        h.coordinator.moveRows(1)
        h.coordinator.moveRows(1) // no row below: the next result, which is the first
        h.coordinator.trigger(.forward)
        h.coordinator.move(.backward)
        h.coordinator.stepBack() // ⇧ is for capitals now
        #expect(h.presenter.log == ["select 2", "select 0", "select 1", "select 0"])
        #expect(h.coordinator.isSessionOpen)
    }

    @Test func tabsAreAskedForOnlyByASearch() {
        let h = Harness()
        h.show()
        h.coordinator.trigger(.forward)
        h.release()
        #expect(h.tabs.asked.isEmpty)
        let other = searching()
        #expect(other.tabs.asked == [[1, 2, 3]])
        other.coordinator.cancel()
        #expect(other.tabs.cancels == 1)
    }

    @Test func tabsCanBeSwitchedOff() {
        let h = Harness()
        h.coordinator.configuration.findsTabs = false
        h.show()
        h.coordinator.beginSearch()
        #expect(h.tabs.asked.isEmpty && h.presenter.log.last == "search ⌥")
    }

    @Test func lateTabsAreAddedWithoutMovingTheSelection() {
        let h = searching()
        h.coordinator.searchTextChanged("w")
        h.coordinator.move(.forward)
        h.tabs.deliver?(1, [FakeTabs.tab("W", window: 3)])
        #expect(h.presenter.log.last == "show [1, 2, 3, \"W\"] sel=1")
    }

    @Test func lateTabsAreSelectedWhenThereWasNothing() {
        let h = searching()
        h.coordinator.searchTextChanged("news")
        h.tabs.deliver?(1, [FakeTabs.tab("News", window: 3)])
        #expect(h.presenter.log == ["show [] sel=nil", "show [\"News\"] sel=0"])
    }

    @Test func tabsBeforeAnyTextChangeNothing() {
        let h = searching()
        h.tabs.deliver?(1, [FakeTabs.tab("News", window: 3)])
        #expect(h.presenter.log.isEmpty)
    }

    @Test func choosingATabFocusesItsWindow() {
        let h = searching()
        h.tabs.deliver?(1, [FakeTabs.tab("News", window: 3)])
        h.coordinator.searchTextChanged("news")
        h.coordinator.confirm()
        #expect(h.tabs.opened == ["News"] && h.focuser.focused == [3])
        #expect(h.presenter.log.dropFirst().first == "dismiss", "the keyboard goes back first")
    }

    @Test func choosingATabOfTheWindowInFrontOnlyChangesTabs() {
        let h = searching()
        h.tabs.deliver?(1, [FakeTabs.tab("News", window: 1)])
        h.coordinator.searchTextChanged("news")
        h.coordinator.confirm()
        #expect(h.tabs.opened == ["News"] && h.focuser.focused.isEmpty)
    }

    @Test func aTabOfAnUnknownWindowIsRaisedByItsBrowser() {
        let h = searching()
        h.tabs.deliver?(1, [FakeTabs.tab("News", window: nil)])
        h.coordinator.searchTextChanged("news")
        h.coordinator.pointerActivated(0)
        #expect(h.tabs.opened == ["News raised"] && h.focuser.focused.isEmpty)
    }

    @Test func tabsOfWindowsLeftOutAreNotFound() {
        let h = Harness()
        h.catalog.orderedWindows[2].isMinimized = true
        h.coordinator.configuration.filter.showsMinimized = false
        h.show()
        h.coordinator.beginSearch()
        #expect(h.tabs.asked == [[1, 2, 3]], "all windows of the browser, to tell them apart")
        h.tabs.deliver?(1, [FakeTabs.tab("News", window: 3), FakeTabs.tab("Newer", window: 2), FakeTabs.tab("Newest", window: 1)])
        h.coordinator.searchTextChanged("new")
        #expect(h.presenter.log.last == "show [\"Newest\", \"Newer\"] sel=0", "in the order of their windows")
    }

    @Test func aWindowThatClosesLeavesTheResults() {
        let h = searching()
        h.coordinator.searchTextChanged("w")
        h.coordinator.move(.forward)
        h.close(2)
        #expect(h.presenter.log.last == "show [1, 3] sel=1 removed")
        h.close(1)
        #expect(h.presenter.log.last == "show [3] sel=0 removed")
        h.coordinator.confirm()
        #expect(h.focuser.focused == [3])
    }

    @Test func windowButtonsActOnResultsAndReturnStillSwitches() {
        let h = searching()
        h.tabs.deliver?(1, [FakeTabs.tab("W3", window: 2)])
        h.coordinator.searchTextChanged("w3")
        h.coordinator.act(.minimize, at: 0)
        h.coordinator.act(.close, at: 1) // a tab
        #expect(h.actions.performed == ["minimize 3"])
        h.catalog.orderedWindows[2].isMinimized = true
        h.coordinator.catalogDidChange()
        #expect(h.presenter.log.last == "update 0 minimized")
        h.coordinator.confirm()
        #expect(h.focuser.focused == [3])
    }

    @Test func undecidedBrowsersAreOfferedOnlyWhileSearching() {
        let h = searching()
        h.tabs.undecided?(["Safari"])
        #expect(h.presenter.log == ["offer [\"Safari\"]"])
        h.coordinator.cancel()
        h.show()
        h.tabs.undecided?(["Safari"])
        h.tabs.deliver?(1, [])
        #expect(h.presenter.log.filter { $0.hasPrefix("offer") }.count == 1)
    }
}

@MainActor @Suite struct AppsWithoutWindowsTests {
    private static func id(_ pid: Int32) -> UInt32 { WindowID.app(pid).raw }

    private func harness(listed: Bool = true, windows: [UInt32] = [1, 2]) -> Harness {
        let h = Harness(windows: windows)
        h.catalog.appsWithoutWindows = [(7, "Notes"), (8, "Maps")].map { WindowSnapshot(app: AppFacts(pid: $0.0, name: $0.1, bundleID: "id.\($0.1)")) }
        h.coordinator.configuration.filter.showsAppsWithoutWindows = listed
        return h
    }

    @Test func theyFollowTheWindowsAndCanBeChosen() {
        let h = harness()
        h.show()
        #expect(h.presenter.log == ["present [1, 2, \(Self.id(7)), \(Self.id(8))] sel=1"])
        h.coordinator.move(.forward)
        h.release()
        #expect(h.focuser.focused == [Self.id(7)])
    }

    @Test func theyAreLeftOutUnlessWanted() {
        let h = harness(listed: false)
        h.show()
        #expect(h.presenter.log == ["present [1, 2] sel=1"])
    }

    @Test func otherShortcutsAndExceptionsLeaveThemOut() {
        for scope in [SwitcherScope.activeApp, .screen] {
            let h = harness()
            h.catalog.frontmostApp = 1
            h.coordinator.trigger(.forward, scope: scope)
            h.scheduler.advance(by: 0.1)
            #expect(h.presenter.log == ["present [1, 2] sel=1"])
        }
        let h = harness()
        h.coordinator.configuration.filter.leftOutApps = ["id.Notes"]
        h.show()
        #expect(h.presenter.log == ["present [1, 2, \(Self.id(8))] sel=1"])
    }

    @Test func aTileStaysWhileItsAppRunsAndGoesWithIt() {
        let h = harness()
        h.show()
        h.catalog.appsWithoutWindows.removeFirst()
        h.catalog.running = [7]
        h.coordinator.catalogDidChange()
        #expect(h.presenter.log.count == 1, "it opened a window, nothing moves")
        h.catalog.running = []
        h.coordinator.catalogDidChange()
        #expect(h.presenter.log.last == "remove 2 sel=1")
    }

    @Test func aWindowClosingDoesNotTakeThemAway() {
        let h = harness()
        h.show()
        h.close(2)
        #expect(h.presenter.log.last == "remove 1 sel=1")
    }

    @Test func hidingOneShowsOnItsTile() {
        let h = harness()
        h.show()
        h.catalog.appsWithoutWindows[0].isAppHidden = true
        h.coordinator.catalogDidChange()
        #expect(h.presenter.log.last == "update 2 hidden")
    }

    @Test func aSearchFindsThemEvenWhenNotListed() {
        let h = harness(listed: false)
        h.show()
        h.coordinator.beginSearch()
        h.coordinator.searchTextChanged("not")
        #expect(h.presenter.log.last == "show [\(Self.id(7))] sel=0")
        h.coordinator.searchTextChanged("")
        #expect(h.presenter.log.last == "show [1, 2] sel=1")
        h.coordinator.searchTextChanged("not")
        h.coordinator.confirm()
        #expect(h.focuser.focused == [Self.id(7)])
    }

    @Test func oneThatQuitsLeavesTheResults() {
        let h = harness(listed: false)
        h.show()
        h.coordinator.beginSearch()
        h.coordinator.searchTextChanged("a")
        #expect(h.presenter.log.last?.contains("\(Self.id(8))") == true)
        h.catalog.appsWithoutWindows.removeLast()
        h.coordinator.catalogDidChange()
        #expect(h.presenter.log.last?.contains("\(Self.id(8))") == false)
    }

    @Test func oneThatLosesItsLastWindowIsFoundInTheSameSession() {
        for listed in [true, false] {
            let h = harness(listed: listed)
            h.show()
            h.catalog.appsWithoutWindows.append(WindowSnapshot(app: AppFacts(pid: 9, name: "Pages")))
            h.close(2)
            h.coordinator.beginSearch()
            h.coordinator.searchTextChanged("pages")
            #expect(h.presenter.log.last == "show [\(Self.id(9))] sel=0")
        }
    }

    @Test func aFoundAppShowsItsNewState() {
        let h = harness(listed: false)
        h.show()
        h.coordinator.beginSearch()
        h.coordinator.searchTextChanged("notes")
        let count = h.presenter.log.count
        h.catalog.appsWithoutWindows[0].isAppHidden = true
        h.coordinator.catalogDidChange()
        #expect(h.presenter.log.count == count + 1 && h.presenter.log.last == "show [\(Self.id(7))] sel=0")
    }

    @Test func aBlindTapInTheOnlyAppChangesNothing() {
        let h = harness(windows: [])
        h.catalog.appsWithoutWindows.removeLast()
        h.catalog.focusedWindow = nil
        h.catalog.frontmostApp = 7
        h.coordinator.trigger(.forward)
        h.release()
        #expect(h.focuser.focused.isEmpty)
        h.show()
        h.release()
        #expect(h.focuser.focused == [Self.id(7)], "seen and chosen, it may open a window")
    }

    @Test func aTapFromAnAppWithoutWindowsGoesToTheNext() {
        let h = harness(windows: [])
        h.catalog.focusedWindow = nil
        h.catalog.frontmostApp = 7
        h.coordinator.trigger(.forward)
        h.release()
        #expect(h.focuser.focused == [Self.id(8)])
    }

    @Test func noPictureIsAskedFor() {
        let h = Harness(windows: [1, 2], thumbnailsEnabled: true)
        h.catalog.appsWithoutWindows = [WindowSnapshot(app: AppFacts(pid: 7, name: "Notes"))]
        h.coordinator.configuration.filter.showsAppsWithoutWindows = true
        h.show()
        #expect(h.thumbnails.requested.map(Set.init) == [[1, 2]])
    }

    @Test func aRefusedCloseLeavesTheTile() {
        let h = harness(windows: [1])
        h.actions.accepts = false
        h.show()
        h.coordinator.act(.close)
        #expect(h.actions.performed == ["close \(Self.id(7))"] && !h.presenter.log.contains { $0.hasPrefix("remove") })
    }
}

@MainActor @Suite struct BadgeAndDropTests {
    private let file = URL(fileURLWithPath: "/tmp/a.png")

    @Test func knownBadgesAreThereAtOnceAndNewOnesFollow() {
        let h = Harness()
        h.badges.badges = [1: "3"]
        h.show()
        #expect(h.presenter.badges == [[1: "3"]])
        h.badges.deliver?([1: "4"])
        #expect(h.presenter.badges == [[1: "3"], [1: "4"]])
        #expect(h.presenter.log.count == 1, "nothing else changes")
    }

    @Test func badgesAreReadAgainWhileTheSwitcherIsOpen() {
        let h = Harness()
        h.show()
        h.badges.deliver = nil
        h.scheduler.advance(by: 2)
        h.badges.deliver?([1: "5"])
        #expect(h.presenter.badges.last == [1: "5"])
        h.release()
        #expect(h.scheduler.pendingCount == 0)
    }

    @Test func badgesForAnEarlierSessionAreNotShown() {
        let h = Harness()
        h.show()
        let late = h.badges.deliver
        h.release()
        h.show()
        let count = h.presenter.badges.count
        late?([1: "9"])
        #expect(h.presenter.badges.count == count)
    }

    @Test func badgesBeforeThePanelShowsAreLeftToThePanel() {
        let h = Harness()
        h.coordinator.trigger(.forward)
        h.badges.deliver?([1: "4"])
        #expect(h.presenter.badges.isEmpty)
    }

    @Test func droppingOpensTheFilesAndEndsTheSessionWithoutSwitching() {
        let h = Harness()
        h.show()
        #expect(h.coordinator.dropped([file], at: 2))
        #expect(h.files.opened == ["[\"a.png\"] in 1"] && h.focuser.focused.isEmpty && !h.coordinator.isSessionOpen)
        #expect(!h.coordinator.dropped([file], at: 2), "there is no tile any more")
    }

    @Test func nothingIsOpenedByADropOnATabOrOfNothing() {
        let h = Harness()
        h.show()
        #expect(!h.coordinator.dropped([], at: 1) && !h.coordinator.dropped([file], at: 9))
        h.coordinator.beginSearch()
        h.tabs.deliver?(1, [FakeTabs.tab("Report", window: 1)])
        h.coordinator.searchTextChanged("report")
        #expect(!h.coordinator.dropped([file], at: 0))
        #expect(h.files.opened.isEmpty && h.coordinator.isSessionOpen)
    }
}

@Suite struct DockBadgeTests {
    @Test func longBadgesAreShortened() {
        let expected = ["3": "3", "99+": "99+", "999": "999", "1204": "999+", "1,204": "999+", "!": "!", "NEW!": "NEW!", "Updating": "•"]
        for (badge, short) in expected { #expect(DockBadge.short(badge) == short) }
    }

    @Test func onlyTheFirstTileOfAnAppHasItsBadge() {
        let windows = [(1, 5), (2, 6), (3, 5)].map { WindowSnapshot(id: WindowID($0.0), pid: $0.1, appName: "A", title: "") }
        #expect(DockBadge.places([5: "2", 9: "1"], among: windows) == ["2", nil, nil])
    }

    @Test func itIsSpoken() {
        let mail = WindowSnapshot(id: WindowID(1), pid: 1, appName: "Mail", title: "Inbox")
        #expect(SelectionAnnouncement.text(for: mail, badge: "3", position: 1, total: 2) == "Mail, 3 new items, Inbox, 1 of 2")
        #expect(SelectionAnnouncement.text(for: mail, badge: "1", position: 1, total: 2) == "Mail, 1 new item, Inbox, 1 of 2")
        #expect(SelectionAnnouncement.text(for: mail, badge: "!", position: 1, total: 2) == "Mail, Badge !, Inbox, 1 of 2")
        let notes = WindowSnapshot(app: AppFacts(pid: 7, name: "Notes"))
        #expect(SelectionAnnouncement.text(for: notes, position: 2, total: 2) == "Notes, App, 2 of 2")
        #expect(DockBadge.spoken("1,204") == "1,204 new items" && DockBadge.spoken("…") == "Badge …")
    }
}

@MainActor @Suite struct ArrangeInTheSwitcherTests {
    @Test func theSelectedWindowIsArrangedAndReleaseDoesNotSwitch() {
        let h = Harness()
        h.show()
        #expect(h.coordinator.arrange(.right, otherScreen: false))
        #expect(h.arranger.arranged == ["right 2"])
        #expect(h.presenter.log.last == "disarmed")
        h.release()
        #expect(h.focuser.focused.isEmpty)
        #expect(h.actions.performed.isEmpty)
    }

    @Test func beforeThePanelShowsTheWindowInFrontIsMeant() {
        let h = Harness()
        h.coordinator.trigger(.forward)
        #expect(!h.coordinator.arrange(.left, otherScreen: false))
        #expect(h.arranger.arranged.isEmpty)
    }

    @Test func withoutASessionTheWindowInFrontIsMeant() {
        let h = Harness()
        #expect(!h.coordinator.arrange(.up, otherScreen: true))
    }

    @Test func aRefusalArmsAgain() {
        let h = Harness()
        h.arranger.accepts = false
        h.show()
        _ = h.coordinator.arrange(.left, otherScreen: true)
        #expect(h.arranger.arranged == ["left⇧ 2"])
        #expect(h.presenter.log.last == "armed")
        h.release()
        #expect(h.focuser.focused == [2])
    }

    @Test func movingTheSelectionArmsAgain() {
        let h = Harness()
        h.show()
        _ = h.coordinator.arrange(.up, otherScreen: false)
        h.coordinator.move(.forward)
        h.release()
        #expect(h.focuser.focused == [3])
    }
}
