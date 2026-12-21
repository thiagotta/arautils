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
    public var onTrigger: (@MainActor (SwitcherMachine.Direction, SwitcherScope, TimeInterval) -> Void)?
    public var onMove: (@MainActor (SwitcherMachine.Direction) -> Void)?
    /// ⇧ went down during a session.
    public var onStepBack: (@MainActor () -> Void)?
    /// ↑ (-1) or ↓ (+1).
    public var onMoveRows: (@MainActor (Int) -> Void)?
    public var onCancel: (@MainActor () -> Void)?
    public var onAction: (@MainActor (WindowAction) -> Void)?
    public var onSearch: (@MainActor () -> Void)?
    public var onHoldChanged: (@MainActor (Bool) -> Void)?
    /// A layout key during a session that needs a key of its own, because the hold modifiers are
    /// not among the layout modifiers: the arrow, and whether ⇧ was held.
    public var onArrange: (@MainActor (Arrow, Bool) -> Void)?
    /// Held with the arrows to arrange windows; nil when that is off.
    public var layoutModifiers: Modifiers?
    /// Escape cancelled a drag that went on in another app after the switcher: the app and the
    /// window the drag came from.
    public var onDragCancelled: (@MainActor (pid_t, CGWindowID?) -> Void)?

    private static let actionKeys: [(Character, WindowAction)] = [
        ("w", .close), ("m", .minimize), ("f", .fullscreen), ("h", .hideApp), ("q", .quitApp),
    ]

    private static let searchKey: Character = "s"

    /// The letters that do something in the switcher, as keys in the current keyboard layout.
    public static var actionKeyCodes: [UInt32] {
        (actionKeys.map(\.0) + [searchKey]).compactMap { KeyboardLayout.keyCode(for: $0) }
    }

    /// What opens the switcher, by what it is for: the modifiers are held, the key is tapped.
    private var shortcuts: [SwitcherScope: KeyCombo] = [:]
    /// Whose modifiers count: the session's, or the last one's.
    private var scope = SwitcherScope.allWindows
    /// The modifiers held for the duration of a session.
    private var hold: Modifiers { shortcuts[scope]?.modifiers ?? [] }

    private let hotkeys = HotkeyCenter.shared
    private var triggerKeys: [HotkeyCenter.Registration] = []
    private var sessionKeys: [HotkeyCenter.Registration] = []
    private let repeater = KeyRepeater()
    private var watcher: ModifierWatcher?
    private var isShiftDown = false
    /// Escape for a drag that goes on after the session, until the button goes up.
    private var dragKeys: [HotkeyCenter.Registration] = []
    private var dragTimer: Timer?
    /// The session's Escape has cancelled the drag already.
    private var hasCancelledDrag = false
    /// Where a drag under way when the session began comes from. Noted then, because bringing a
    /// window forward looks like a click to the event tap.
    private var dragSource: (app: pid_t, window: CGWindowID?)?
    private var wakeToken: NSObjectProtocol?

    public init() {}

    public var isActive: Bool { !triggerKeys.isEmpty }

    /// Registers these shortcuts and starts watching the modifiers. Returns those macOS refused;
    /// when that includes the one for all windows, nothing is registered.
    public func activate(_ shortcuts: [SwitcherScope: KeyCombo]) -> Set<SwitcherScope> {
        deactivate()
        // Reading the layout is slow the first time only; do it before the first session needs it.
        _ = KeyboardLayout.keyCode(for: "w")
        self.shortcuts = shortcuts
        var refused: Set<SwitcherScope> = []
        for scope in SwitcherScope.allCases {
            guard let shortcut = shortcuts[scope] else { continue }
            let forward = register(shortcut, .forward, scope: scope)
            let backward = register(shortcut.adding(.shift), .backward, scope: scope)
            if let forward {
                triggerKeys += [forward, backward].compactMap { $0 }
            } else {
                if let backward { hotkeys.unregister(backward) }
                refused.insert(scope)
            }
        }
        guard !refused.contains(.allWindows) else {
            deactivate()
            return refused
        }

        let watcher = ModifierWatcher { [weak self] modifiers in
            guard let self else { return }
            let shiftWentDown = modifiers.contains(.shift) && !self.isShiftDown
            self.isShiftDown = modifiers.contains(.shift)
            self.onHoldChanged?(modifiers.contains(self.hold))
            // With a layout modifier the switcher does not hold, ⇧ belongs to a layout key.
            let isLayoutKey = self.layoutModifiers.map { !$0.subtracting(self.hold).isDisjoint(with: modifiers) } ?? false
            if shiftWentDown, !self.sessionKeys.isEmpty, !isLayoutKey {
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
        return refused
    }

    private func register(
        _ combo: KeyCombo, _ direction: SwitcherMachine.Direction, scope: SwitcherScope
    ) -> HotkeyCenter.Registration? {
        hotkeys.register(combo) { [weak self] time in
            guard let self else { return }
            let isOther = !self.sessionKeys.isEmpty && scope != self.scope
            self.onTrigger?(direction, scope, time)
            guard !isOther else { return }
            self.repeatWhileHeld(combo.keyCode) { [weak self] in self?.onMove?(direction) }
        }
    }

    public func deactivate() {
        dropSessionKeys()
        releaseDragEscape()
        triggerKeys.forEach(hotkeys.unregister)
        triggerKeys = []
        watcher?.stop()
        watcher = nil
        if let wakeToken { NSWorkspace.shared.notificationCenter.removeObserver(wakeToken) }
        wakeToken = nil
    }

    // MARK: SessionInput

    public var isHoldDown: Bool { ModifierWatcher.current.contains(hold) }

    public func sessionDidBegin(_ scope: SwitcherScope) {
        guard sessionKeys.isEmpty else { return }
        self.scope = scope
        releaseDragEscape()
        hasCancelledDrag = false
        dragSource = draggingApp.map { ($0, watcher?.clickedWindow) }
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
        add(KeyCode.escape, repeats: false) { [weak self] in
            // With ⌥ held, Escape is the switcher's; during a drag it is also meant for the drag.
            if let self, let app = self.dragSource?.app, DragCancellation.isButtonDown {
                Log.switcher.notice("Escape during a drag: cancelling it")
                DragCancellation.sendEscape(to: app)
                self.hasCancelledDrag = true
            }
            self?.onCancel?()
        }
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
        if let layout = layoutModifiers, !hold.isSubset(of: layout) {
            // Otherwise the layout keys themselves are pressed, and the switcher gets them from there.
            let modifiers = layout.union(hold)
            for arrow in Arrow.allCases {
                for otherScreen in [false, true] {
                    let combo = KeyCombo(keyCode: arrow.keyCode, modifiers: otherScreen ? modifiers.union(.shift) : modifiers)
                    let registration = hotkeys.register(combo) { [weak self] _ in
                        self?.repeater.stop()
                        self?.onArrange?(arrow, otherScreen)
                    }
                    if let registration { sessionKeys.append(registration) }
                }
            }
        }
        // A shortcut chosen before there was a search may use the same key, and then comes first.
        if let keyCode = KeyboardLayout.keyCode(for: Self.searchKey), shortcuts[scope]?.keyCode != keyCode {
            add(keyCode, repeats: false) { [weak self] in self?.onSearch?() }
        }
    }

    /// The shortcuts that open the switcher stay and step through the results.
    public func searchDidBegin() -> Modifiers {
        dropSessionKeys()
        return hold.intersection(ModifierWatcher.current)
    }

    public func sessionDidEnd() {
        dropSessionKeys()
        defer { dragSource = nil }
        guard !hasCancelledDrag, DragCancellation.isButtonDown, let source = dragSource else { return }
        holdDragEscape(for: source.app, window: source.window)
    }

    private func dropSessionKeys() {
        repeater.stop()
        sessionKeys.forEach(hotkeys.unregister)
        sessionKeys = []
    }

    // MARK: Drags

    /// The app the button last went down in while it is still down, unless that is AraUtils.
    private var draggingApp: pid_t? {
        guard DragCancellation.isButtonDown, let app = watcher?.clickedApp, app != ProcessInfo.processInfo.processIdentifier else { return nil }
        return app
    }

    /// The drag goes on in another app, where Escape would not reach it. Until the button goes up,
    /// Escape cancels it, as it does without the switcher, and goes back to where it came from.
    private func holdDragEscape(for app: pid_t, window: CGWindowID?) {
        releaseDragEscape()
        for modifiers in [Modifiers(), hold] {
            let registration = hotkeys.register(KeyCombo(keyCode: KeyCode.escape, modifiers: modifiers)) { [weak self] _ in
                Log.switcher.notice("Escape after the switcher: cancelling the drag")
                DragCancellation.sendEscape(to: app)
                self?.releaseDragEscape()
                self?.onDragCancelled?(app, window)
            }
            if let registration { dragKeys.append(registration) }
        }
        Log.switcher.notice("Escape is kept for the drag (\(self.dragKeys.count, privacy: .public) keys)")
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                if !DragCancellation.isButtonDown { self?.releaseDragEscape() }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        dragTimer = timer
    }

    private func releaseDragEscape() {
        if !dragKeys.isEmpty { Log.switcher.notice("Escape is free again") }
        dragTimer?.invalidate()
        dragTimer = nil
        dragKeys.forEach(hotkeys.unregister)
        dragKeys = []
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
