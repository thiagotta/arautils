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
        let app = application
        DispatchQueue.global(qos: .utility).async {
            let icon = app.icon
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
    /// ⇧ went down during a session.
    public var onStepBack: (@MainActor () -> Void)?
    /// ↑ (-1) or ↓ (+1).
    public var onMoveRows: (@MainActor (Int) -> Void)?
    public var onCancel: (@MainActor () -> Void)?
    public var onAction: (@MainActor (WindowAction) -> Void)?
    public var onHoldChanged: (@MainActor (Bool) -> Void)?

    private static let actionKeys: [(Character, WindowAction)] = [
        ("w", .close), ("m", .minimize), ("f", .fullscreen), ("h", .hideApp), ("q", .quitApp),
    ]

    /// The keys that act on windows, in the current keyboard layout.
    public static var actionKeyCodes: [UInt32] { actionKeys.compactMap { KeyboardLayout.keyCode(for: $0.0) } }

    /// What opens the switcher: its modifiers are held, its key is tapped.
    public private(set) var shortcut = KeyCombo(keyCode: KeyCode.tab, modifiers: .option)
    /// The modifiers held for the duration of a session.
    public var hold: Modifiers { shortcut.modifiers }

    private let hotkeys = HotkeyCenter.shared
    private var triggerKeys: [HotkeyCenter.Registration] = []
    private var sessionKeys: [HotkeyCenter.Registration] = []
    private let repeater = KeyRepeater()
    private var watcher: ModifierWatcher?
    private var isShiftDown = false
    private var wakeToken: NSObjectProtocol?

    public init() {}

    public var isActive: Bool { !triggerKeys.isEmpty }

    /// Uses another shortcut from now on. Returns false, and goes back to the old one, when macOS
    /// refuses. Should the old one be gone by then too, `isActive` is false.
    public func setShortcut(_ new: KeyCombo) -> Bool {
        guard new != shortcut else { return true }
        let old = shortcut
        let wasActive = isActive
        deactivate()
        shortcut = new
        guard wasActive, !activate() else { return true }
        shortcut = old
        activate()
        return false
    }

    /// Registers the trigger shortcuts and starts watching the hold modifier.
    /// Returns false when the trigger could not be registered.
    @discardableResult
    public func activate() -> Bool {
        guard !isActive else { return true }
        // Reading the layout is slow the first time only; do it before the first session needs it.
        _ = KeyboardLayout.keyCode(for: "w")
        let shortcut = self.shortcut
        let forward = hotkeys.register(shortcut) { [weak self] time in
            self?.onTrigger?(.forward, time)
            self?.repeatWhileHeld(shortcut.keyCode) { [weak self] in self?.onMove?(.forward) }
        }
        let backward = hotkeys.register(shortcut.adding(.shift)) { [weak self] time in
            self?.onTrigger?(.backward, time)
            self?.repeatWhileHeld(shortcut.keyCode) { [weak self] in self?.onMove?(.backward) }
        }
        triggerKeys = [forward, backward].compactMap { $0 }
        guard forward != nil else {
            deactivate()
            return false
        }

        let hold = self.hold
        let watcher = ModifierWatcher { [weak self] modifiers in
            guard let self else { return }
            let shiftWentDown = modifiers.contains(.shift) && !self.isShiftDown
            self.isShiftDown = modifiers.contains(.shift)
            self.onHoldChanged?(modifiers.contains(hold))
            if shiftWentDown, !self.sessionKeys.isEmpty {
                // A ⇥ still held down must not go on stepping forward.
                self.repeater.stop()
                self.onStepBack?()
            }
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
        // Changes can be missed, and ⇧ held from opening backwards must not count as a press.
        isShiftDown = ModifierWatcher.current.contains(.shift)
        func add(
            _ keyCode: UInt32, repeats: Bool = true, withCommand: Bool = false, _ action: @escaping @MainActor () -> Void
        ) {
            let combo = KeyCombo(keyCode: keyCode, modifiers: hold)
            // Shift may still be held from stepping backwards, so capture both variants.
            var variants = [combo, combo.adding(.shift)]
            if withCommand, !hold.contains(.command) { variants += variants.map { $0.adding(.command) } }
            for variant in variants {
                let handler: HotkeyCenter.Handler = { [weak self] _ in
                    // A ⇥ still held down must not move the selection away from what this key did.
                    self?.repeater.stop()
                    action()
                    if repeats { self?.repeatWhileHeld(keyCode, action) }
                }
                if let registration = hotkeys.register(variant, handler: handler) {
                    sessionKeys.append(registration)
                }
            }
        }
        add(KeyCode.escape, repeats: false) { [weak self] in self?.onCancel?() }
        add(KeyCode.rightArrow) { [weak self] in self?.onMove?(.forward) }
        add(KeyCode.leftArrow) { [weak self] in self?.onMove?(.backward) }
        add(KeyCode.downArrow) { [weak self] in self?.onMoveRows?(1) }
        add(KeyCode.upArrow) { [weak self] in self?.onMoveRows?(-1) }
        for (letter, action) in Self.actionKeys {
            guard let keyCode = KeyboardLayout.keyCode(for: letter) else { continue }
            // ⌘W out of habit would otherwise reach the app in front as ⌥⌘W, which closes all its
            // windows.
            add(keyCode, repeats: false, withCommand: true) { [weak self] in self?.onAction?(action) }
        }
    }

    public func sessionDidEnd() {
        repeater.stop()
        sessionKeys.forEach(hotkeys.unregister)
        sessionKeys = []
    }

    /// Global shortcuts fire once per press; repeat the step while the key and the hold modifier
    /// both stay down and a session is open.
    private func repeatWhileHeld(_ keyCode: UInt32, _ action: @escaping @MainActor () -> Void) {
        repeater.begin(
            keyCode: keyCode,
            whileTrue: { [weak self] in
                guard let self else { return false }
                return !self.sessionKeys.isEmpty && self.isHoldDown
            },
            action: action
        )
    }
}
