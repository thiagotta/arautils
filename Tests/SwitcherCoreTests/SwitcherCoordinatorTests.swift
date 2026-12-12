import Foundation
import Testing
@testable import SwitcherCore

@MainActor private final class FakeCatalog: CatalogProviding {
    var orderedWindows: [WindowSnapshot] = []
    var focusedWindow: WindowID?
    var refreshRequests = 0
    func requestRefresh() { refreshRequests += 1 }
}

@MainActor private final class FakePresenter: SwitcherPresenting {
    var log: [String] = []
    func present(items: [WindowSnapshot], selection: Int?) {
        log.append("present \(items.map(\.id.raw)) sel=\(selection.map(String.init) ?? "nil")")
    }
    func select(_ index: Int) { log.append("select \(index)") }
    func remove(at index: Int, selection: Int?) { log.append("remove \(index) sel=\(selection.map(String.init) ?? "nil")") }
    func dismiss() { log.append("dismiss") }
}

@MainActor private final class FakeFocuser: WindowFocusing {
    var focused: [UInt32] = []
    func focus(_ window: WindowSnapshot) { focused.append(window.id.raw) }
}

@MainActor private final class FakeInput: SessionInput {
    var isHoldDown = true
    var began = 0
    var ended = 0
    func sessionDidBegin() { began += 1 }
    func sessionDidEnd() { ended += 1 }
}

@MainActor private final class FakeScheduler: Scheduling {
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

@MainActor private struct Harness {
    let catalog = FakeCatalog()
    let presenter = FakePresenter()
    let focuser = FakeFocuser()
    let input = FakeInput()
    let scheduler = FakeScheduler()
    let coordinator: SwitcherCoordinator

    init(windows: [UInt32] = [1, 2, 3], focused: UInt32? = 1) {
        catalog.orderedWindows = windows.map { WindowSnapshot(id: WindowID($0), pid: 1, appName: "App", title: "W\($0)") }
        catalog.focusedWindow = focused.map(WindowID.init)
        coordinator = SwitcherCoordinator(
            catalog: catalog, presenter: presenter, focuser: focuser, input: input, scheduler: scheduler
        )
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
}
