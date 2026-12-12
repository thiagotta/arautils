import AppKit
import Testing
@testable import AraUtils

@MainActor @Suite(.serialized) struct AppWindowsTests {
    private final class Dock { var states: [Bool] = [] }

    private func make() -> (AppWindows, Dock) {
        _ = NSApplication.shared
        let dock = Dock()
        return (AppWindows(setInDock: { dock.states.append($0) }), dock)
    }

    private func window(_ title: String) -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 120), styleMask: [.titled, .closable], backing: .buffered, defer: true)
        window.title = title
        window.isReleasedWhenClosed = false
        // Nothing has to be seen of it.
        window.alphaValue = 0
        return window
    }

    private func post(_ name: Notification.Name, _ window: NSWindow) { NotificationCenter.default.post(name: name, object: window) }
    private func turn() async { await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } } }

    @Test func inTheDockWhileAWindowIsOpen() async {
        let (windows, dock) = make()
        let settings = window("Shortcuts"), setup = window("AraUtils")
        windows.show(settings, as: "Settings")
        windows.show(setup)
        #expect(dock.states == [true])
        #expect(Set(windows.open.map(\.title)) == ["Settings", "AraUtils"])
        settings.close()
        await turn()
        #expect(dock.states == [true], "one is still open")
        setup.close()
        await turn()
        #expect(dock.states == [true, false] && windows.open.isEmpty)
    }

    @Test func openedAgainAtOnceItStaysInTheDock() async {
        let (windows, dock) = make()
        let settings = window("Settings")
        windows.show(settings)
        settings.close()
        windows.show(settings)
        await turn()
        #expect(dock.states.last == true)
        settings.close()
    }

    @Test func theOneUsedLastComesFirst() {
        let (windows, _) = make()
        let settings = window("Settings"), setup = window("Setup")
        windows.show(settings)
        windows.show(setup)
        post(NSWindow.didBecomeKeyNotification, settings)
        #expect(windows.open.first?.window === settings && windows.focused === settings)
        post(NSWindow.didResignKeyNotification, settings)
        #expect(windows.focused == nil && windows.open.first?.window === settings)
        settings.close()
        setup.close()
        #expect(!windows.bringForward(), "nothing left to bring forward")
    }

    @Test func otherWindowsDoNotCount() {
        let (windows, dock) = make()
        post(NSWindow.didBecomeKeyNotification, window("The switcher"))
        #expect(windows.open.isEmpty && dock.states.isEmpty)
    }
}

@MainActor @Suite struct ReturnTripTests {
    private final class State { var looks = 0, arrivals = 0, isDone = false }

    /// Other tests share the main thread, so nothing here can count on an exact time.
    private func wait(_ condition: () -> Bool) async throws {
        for _ in 0..<300 where !condition() { try await Task.sleep(for: .milliseconds(10)) }
    }

    @Test func comesBackOnceWhenDone() async throws {
        let trip = ReturnTrip(interval: 0.01), state = State()
        trip.wait(look: { state.looks += 1 }, until: { state.isDone }, then: { state.arrivals += 1 })
        try await wait { state.looks > 1 }
        #expect(state.looks > 1 && state.arrivals == 0)
        state.isDone = true
        try await wait { !trip.isWaiting }
        try await Task.sleep(for: .milliseconds(30))
        #expect(state.arrivals == 1 && !trip.isWaiting)
    }

    @Test func staysAwayWhenCancelledOrTooLate() async throws {
        let cancelled = ReturnTrip(interval: 0.01), late = ReturnTrip(interval: 0.01, patience: 0.03), state = State()
        cancelled.wait(until: { state.isDone }, then: { state.arrivals += 1 })
        late.wait(until: { state.isDone }, then: { state.arrivals += 1 })
        cancelled.cancel()
        try await Task.sleep(for: .milliseconds(50))
        state.isDone = true
        try await wait { !late.isWaiting }
        try await Task.sleep(for: .milliseconds(50))
        #expect(state.arrivals == 0 && !late.isWaiting)
    }
}
