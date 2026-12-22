import AppKit
import AraCore
import AraPlatform
import LayoutCore
import LayoutPlatform
import SwitcherCore

/// Registers the layout keys, lets go of them while a shortcut is recorded or an excepted app is
/// in front, and notes those that another app holds. It touches no shortcut but its own.
@MainActor
final class LayoutShortcuts {
    struct System {
        /// Returns a way to let go of the shortcut again, or nil when macOS refuses.
        var register: @MainActor (KeyCombo, @escaping @MainActor () -> Void) -> (@MainActor () -> Void)?

        static var live: System {
            System { combo, action in
                guard let registration = HotkeyCenter.shared.register(combo, handler: { _ in action() }) else { return nil }
                return { HotkeyCenter.shared.unregister(registration) }
            }
        }
    }

    private let system: System
    private let action: (LayoutKey) -> Void
    private(set) var modifiers: Modifiers?
    /// Those of the eight that macOS did not give us, usually because another app holds them.
    private(set) var unavailable: [KeyCombo] = []
    private var releases: [@MainActor () -> Void] = []
    private var isOn = false
    private var isRecording = false
    private var isExcepted = false

    init(system: System = .live, action: @escaping (LayoutKey) -> Void) {
        self.system = system
        self.action = action
    }

    var isActive: Bool { !releases.isEmpty }

    /// Takes the keys. Only while Accessibility is allowed.
    func start(_ modifiers: Modifiers?) {
        self.modifiers = modifiers
        isOn = true
        engage()
    }

    func stop() {
        isOn = false
        engage()
    }

    /// Nil turns the keys off.
    func set(_ modifiers: Modifiers?) {
        self.modifiers = modifiers
        engage()
    }

    func setRecording(_ isRecording: Bool) {
        guard isRecording != self.isRecording else { return }
        self.isRecording = isRecording
        engage()
    }

    func setExcepted(_ isExcepted: Bool) {
        guard isExcepted != self.isExcepted else { return }
        self.isExcepted = isExcepted
        engage()
    }

    private func engage() {
        releases.forEach { $0() }
        releases = []
        unavailable = []
        guard isOn, !isRecording, !isExcepted, let modifiers else { return }
        for combo in LayoutSettings.combos(for: modifiers) {
            guard let key = LayoutSettings.key(for: combo, modifiers: modifiers) else { continue }
            if let release = system.register(combo, { [weak self] in self?.action(key) }) {
                releases.append(release)
            } else {
                unavailable.append(combo)
            }
        }
        if !unavailable.isEmpty {
            Log.layout.notice("Layout keys held elsewhere: \(self.unavailable.map(\.display).joined(separator: " "), privacy: .public)")
        }
    }
}

/// Composition root for arranging windows: the layout keys, the planner and the window mover.
@MainActor
final class LayoutFeature: WindowArranging {
    /// What the feature needs from the window catalog, which the switcher keeps.
    struct Windows {
        /// The focused window of the app in front.
        var focused: @MainActor () -> WindowSnapshot? = { nil }
        var element: @MainActor (WindowID) -> AXUIElement? = { _ in nil }
        /// Asks the app again, after a change it may not announce.
        var rescan: @MainActor (Int32) -> Void = { _ in }
        /// Offers the press to an open switcher. Returns whether it took it.
        var switcher: @MainActor (LayoutKey) -> Bool = { _ in false }
    }

    var windows = Windows()
    private(set) var shortcuts: LayoutShortcuts!
    private let mover = WindowMover()
    private var memory = LayoutMemory()
    private var dragTap: WindowDragTap!
    private var drag = WindowDrag()
    private var dragScreens: [LayoutScreen] = []
    private var lastFrameRead: UInt64 = 0
    private let preview = DropZonePreview()
    /// For live checks: how long each drag event took on the main thread, in seconds.
    private(set) var dragTimes: [Double] = []

    init() {
        shortcuts = LayoutShortcuts { [weak self] key in self?.pressed(key) }
        dragTap = WindowDragTap { [weak self] event in self?.dragEvent(event) }
    }

    // MARK: Dragging

    /// Follows window drags while allowed (Accessibility, window switching on) and switched on.
    func setDropZones(allowed: Bool, on: Bool) {
        if allowed, on {
            if !dragTap.isRunning, dragTap.start() { preview.prepare() }
        } else {
            dragTap.stop()
            drag = WindowDrag()
            preview.hide()
        }
    }

    var isFollowingDrags: Bool { dragTap.isRunning }
    /// For live checks: the preview shown, in AppKit's screen coordinates.
    var previewFrame: CGRect? { preview.shown }

    /// For live checks: forgets the drag times.
    func takeDragTimes() -> [Double] {
        defer { dragTimes = [] }
        return dragTimes
    }

    private func dragEvent(_ event: WindowDragTap.Event) {
        let start = DispatchTime.now().uptimeNanoseconds
        defer { dragTimes.append(Double(DispatchTime.now().uptimeNanoseconds - start) / 1e9) }
        switch event {
        case .pressed(let window, _):
            // Only windows that can be arranged: AraUtils' own, or those the catalog knows.
            let known = window.map { NSApp.window(withWindowNumber: Int($0)) != nil || windows.element(WindowID($0)) != nil } ?? false
            dragScreens = known ? LayoutScreens.current() : []
            drag.pressed(window: known ? window : nil, frame: known ? window.flatMap(currentFrame) : nil)
            lastFrameRead = start
            preview.hide()
        case .dragged(let point, let shift):
            guard drag.window != nil else { return }
            // The WindowServer's answer costs half a millisecond: not on every event.
            if drag.wantsFrame, start - lastFrameRead >= 40_000_000, let window = drag.window, let frame = currentFrame(window) {
                lastFrameRead = start
                drag.windowIsAt(frame)
            }
            show(drag.pointer(at: point, shift: shift, screens: dragScreens))
        case .shift(let shift, let point):
            guard drag.window != nil else { return }
            show(drag.pointer(at: point, shift: shift, screens: dragScreens))
        case .released:
            preview.hide()
            guard let drop = drag.released() else { return }
            // After the app has finished its own drag.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in self?.dropped(drop) }
        }
    }

    private func currentFrame(_ window: UInt32) -> CGRect? {
        if let own = NSApp.window(withWindowNumber: Int(window)) { return LayoutScreens.layoutFrame(own.frame) }
        return LayoutScreens.frames(of: [window])[window]
    }

    private func show(_ target: WindowDrag.Target?) {
        guard let target else { return preview.hide() }
        preview.show(LayoutScreens.appKitFrame(target.frame))
    }

    /// Arranges a dropped window as a key press would, from the frame it had before the drag.
    private func dropped(_ drop: WindowDrag.Drop) {
        let screens = LayoutScreens.current()
        guard let situation = memory.situation(of: drop.window, frame: drop.from, screens: screens) else { return refuse("window not found") }
        let outcome = LayoutOutcome.arrange(frame: drop.target.frame, placement: drop.target.placement, screen: drop.target.screen)
        Log.layout.info("Dropped w\(drop.window): \(String(describing: situation.placement), privacy: .public) → \(String(describing: outcome), privacy: .public)")
        place(drop.window, situation: situation, outcome: outcome) { [weak self] accepted in
            if accepted == false { self?.refuse("the window did not move") }
        }
    }

    /// The catalog changed: forget windows that closed.
    func windowsChanged(alive: Set<WindowID>) {
        memory.keep(Set(alive.map(\.raw)))
    }

    private func pressed(_ key: LayoutKey) {
        if windows.switcher(key) { return }
        guard let window = windows.focused() else { return refuse("no window in front") }
        arrange(key, window: window) { _ in }
    }

    // MARK: WindowArranging

    func arrange(_ arrow: Arrow, otherScreen: Bool, window: WindowSnapshot, completion: @escaping @MainActor (Bool) -> Void) {
        arrange(LayoutKey(arrow, otherScreen: otherScreen), window: window, completion: completion)
    }

    private func arrange(_ key: LayoutKey, window: WindowSnapshot, completion: @escaping @MainActor (Bool) -> Void) {
        // The part on the main thread; the window's answer comes later, as `layout.arrange`.
        let span = PerfSpan("layout.key")
        plan(key, window: window, completion: completion)
        span.end()
    }

    private func plan(_ key: LayoutKey, window: WindowSnapshot, completion: @escaping @MainActor (Bool) -> Void) {
        let start = DispatchTime.now().uptimeNanoseconds
        guard !window.isApp, !window.isMinimized, !window.isFullscreen else {
            refuse("not a window that can be arranged")
            return completion(false)
        }
        let screens = LayoutScreens.current()
        let own = NSApp.window(withWindowNumber: Int(window.id.raw))
        let current = own.map { LayoutScreens.layoutFrame($0.frame) } ?? LayoutScreens.frames(of: [window.id.raw])[window.id.raw]
        guard let current, let situation = memory.situation(of: window.id.raw, frame: current, screens: screens) else {
            refuse("window not found")
            return completion(false)
        }
        let outcome = LayoutPlanner.step(key, from: situation, screens: screens)
        Log.layout.info("\(String(describing: key), privacy: .public) on w\(window.id.raw): \(String(describing: situation.placement), privacy: .public) → \(String(describing: outcome), privacy: .public)")

        func finished(_ accepted: Bool) {
            let ms = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
            Log.perf.debug("layout.arrange \(ms, format: .fixed(precision: 2), privacy: .public) ms")
            if !accepted { refuse("the window did not move") }
            completion(accepted)
        }

        switch outcome {
        case .nothing:
            completion(true)
        case .refuse:
            refuse("no screen there")
            completion(false)
        case .minimize:
            if let own {
                own.miniaturize(nil)
                return finished(true)
            }
            guard let element = windows.element(window.id) else { return finished(false) }
            mover.perform(.minimize, on: element, window: window.id.raw) { [windows] result in
                if result == .minimized { windows.rescan(window.pid) }
                finished(result != .refused)
            }
        case .arrange:
            place(window.id.raw, situation: situation, outcome: outcome) { accepted in
                // Nil: a newer press took over; it reports.
                if let accepted { finished(accepted) } else { completion(true) }
            }
        }
    }

    /// Gives a window the frame of an arrangement and records it. Calls back with whether the window
    /// took it, or nil when a newer request replaced this one.
    private func place(_ window: UInt32, situation: LayoutSituation, outcome: LayoutOutcome, completion: @escaping @MainActor (Bool?) -> Void) {
        guard case .arrange(let frame, let placement, let screen) = outcome else { return completion(false) }
        let request = memory.willArrange(window, from: situation, to: outcome)
        if let own = NSApp.window(withWindowNumber: Int(window)) {
            let size = own.styleMask.contains(.resizable) ? frame.size : own.frame.size
            let placed = LayoutGeometry.align(size: size, target: frame, placement: placement, usable: screen.usable)
            own.setFrame(LayoutScreens.appKitFrame(placed), display: true)
            if let request { memory.didArrange(request, frame: LayoutScreens.layoutFrame(own.frame)) }
            return completion(true)
        }
        guard let element = windows.element(WindowID(window)) else {
            if let request { memory.didFail(request) }
            return completion(false)
        }
        mover.perform(.frame(frame, placement: placement, usable: screen.usable), on: element, window: window) { [weak self] result in
            guard let self else { return }
            switch result {
            case .moved(let received):
                if let request { self.memory.didArrange(request, frame: received) }
                completion(true)
            case .superseded:
                completion(nil)
            case .refused, .minimized:
                if let request { self.memory.didFail(request) }
                completion(false)
            }
        }
    }

    private func refuse(_ reason: StaticString) {
        Log.layout.info("Refused: \(reason, privacy: .public)")
        NSSound.beep()
    }
}
