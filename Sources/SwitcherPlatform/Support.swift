import AppKit
import AraCore
import AraPlatform
import SwitcherCore

/// App icons by process, fetched ahead of time so showing the switcher never waits for one.
@MainActor
public final class AppIconCache {
    private var icons: [pid_t: NSImage] = [:]

    public init() {}

    public func icon(for pid: pid_t) -> NSImage? {
        if let cached = icons[pid] { return cached }
        let icon = NSRunningApplication(processIdentifier: pid)?.icon
        icons[pid] = icon
        return icon
    }

    /// Loads the icon in the background; the first read of an app's icon can take tens of milliseconds.
    public func warm(_ application: NSRunningApplication) {
        let pid = application.processIdentifier
        guard icons[pid] == nil else { return }
        nonisolated(unsafe) let app = application
        DispatchQueue.global(qos: .utility).async {
            nonisolated(unsafe) let icon = app.icon
            DispatchQueue.main.async { [weak self] in
                if let icon { self?.icons[pid] = icon }
            }
        }
    }
}

/// Real time and timers on the main run loop.
@MainActor
public final class MainScheduler: Scheduling {
    private final class TimerJob: Cancellable {
        var timer: Timer?
        func cancel() {
            timer?.invalidate()
            timer = nil
        }
    }

    public init() {}

    public var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    public func after(_ delay: TimeInterval, _ action: @escaping @MainActor () -> Void) -> Cancellable {
        schedule(interval: delay, repeats: false, action)
    }

    public func every(_ interval: TimeInterval, _ action: @escaping @MainActor () -> Void) -> Cancellable {
        schedule(interval: interval, repeats: true, action)
    }

    private func schedule(interval: TimeInterval, repeats: Bool, _ action: @escaping @MainActor () -> Void) -> Cancellable {
        let job = TimerJob()
        let timer = Timer(timeInterval: max(0, interval), repeats: repeats) { _ in
            MainActor.assumeIsolated { action() }
        }
        // Common modes keep the session alive while menus or drags run their own run-loop modes.
        RunLoop.main.add(timer, forMode: .common)
        job.timer = timer
        return job
    }
}

/// The switcher's keyboard: the permanent trigger shortcuts, the keys that exist only during a
/// session, and the state of the hold modifier.
@MainActor
public final class SwitcherKeyboard: SessionInput {
    public var onTrigger: (@MainActor (SwitcherMachine.Direction, TimeInterval) -> Void)?
    public var onMove: (@MainActor (SwitcherMachine.Direction) -> Void)?
    public var onCancel: (@MainActor () -> Void)?
    public var onHoldChanged: (@MainActor (Bool) -> Void)?

    /// The modifier that is held for the duration of a session.
    public let hold: Modifiers = .option

    private let hotkeys = HotkeyCenter.shared
    private var triggerKeys: [HotkeyCenter.Registration] = []
    private var sessionKeys: [HotkeyCenter.Registration] = []
    private var watcher: ModifierWatcher?
    private var wakeToken: NSObjectProtocol?

    public init() {}

    public var isActive: Bool { !triggerKeys.isEmpty }

    /// Registers the trigger shortcuts and starts watching the hold modifier.
    /// Returns false when the trigger could not be registered.
    @discardableResult
    public func activate() -> Bool {
        guard !isActive else { return true }
        let tab = KeyCombo(keyCode: KeyCode.tab, modifiers: hold)
        let forward = hotkeys.register(tab) { [weak self] time in self?.onTrigger?(.forward, time) }
        let backward = hotkeys.register(tab.adding(.shift)) { [weak self] time in self?.onTrigger?(.backward, time) }
        triggerKeys = [forward, backward].compactMap { $0 }
        guard forward != nil else {
            deactivate()
            return false
        }

        let hold = self.hold
        let watcher = ModifierWatcher { [weak self] modifiers in
            self?.onHoldChanged?(modifiers.contains(hold))
        }
        watcher.start()
        self.watcher = watcher
        // Event taps are disabled across sleep; turn ours back on.
        wakeToken = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak watcher] _ in watcher?.reenable() }
        return true
    }

    public func deactivate() {
        sessionDidEnd()
        triggerKeys.forEach(hotkeys.unregister)
        triggerKeys = []
        watcher?.stop()
        watcher = nil
        if let wakeToken { NSWorkspace.shared.notificationCenter.removeObserver(wakeToken) }
        wakeToken = nil
    }

    // MARK: SessionInput

    public var isHoldDown: Bool { ModifierWatcher.current.contains(hold) }

    public func sessionDidBegin() {
        guard sessionKeys.isEmpty else { return }
        func add(_ keyCode: UInt32, _ action: @escaping @MainActor () -> Void) {
            let combo = KeyCombo(keyCode: keyCode, modifiers: hold)
            // Shift may still be held from stepping backwards, so capture both variants.
            for variant in [combo, combo.adding(.shift)] {
                if let registration = hotkeys.register(variant, handler: { _ in action() }) {
                    sessionKeys.append(registration)
                }
            }
        }
        add(KeyCode.escape) { [weak self] in self?.onCancel?() }
        add(KeyCode.rightArrow) { [weak self] in self?.onMove?(.forward) }
        add(KeyCode.leftArrow) { [weak self] in self?.onMove?(.backward) }
    }

    public func sessionDidEnd() {
        sessionKeys.forEach(hotkeys.unregister)
        sessionKeys = []
    }
}
