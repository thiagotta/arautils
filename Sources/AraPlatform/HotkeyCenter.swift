import AraCore
import Carbon.HIToolbox
import Foundation

/// System-wide keyboard shortcuts.
///
/// Uses Carbon hot keys: they are matched before the keystroke is delivered, so the frontmost app
/// never sees it; they keep working while Secure Input is on; and they need no permission.
@MainActor
public final class HotkeyCenter {
    public static let shared = HotkeyCenter()

    public struct Registration: Hashable, Sendable {
        fileprivate let id: UInt32
    }

    /// Called with the time the key press was received, on `ProcessInfo.systemUptime`'s clock.
    public typealias Handler = @MainActor (_ pressedAt: TimeInterval) -> Void

    private static let signature: OSType = 0x4152_4155 // "ARAU"
    private var handlers: [UInt32: Handler] = [:]
    private var references: [UInt32: EventHotKeyRef] = [:]
    private var combos: [UInt32: KeyCombo] = [:]
    private var dragTap: DragKeyTap?
    private var nextID: UInt32 = 1
    private var eventHandler: EventHandlerRef?

    private init() {}

    /// Registers a shortcut. Returns nil when the system refuses, for example because another
    /// app already owns the combination.
    public func register(_ combo: KeyCombo, handler: @escaping Handler) -> Registration? {
        installEventHandlerIfNeeded()
        let id = nextID
        nextID += 1
        var reference: EventHotKeyRef?
        let status = RegisterEventHotKey(
            combo.keyCode, Self.carbonModifiers(combo.modifiers),
            EventHotKeyID(signature: Self.signature, id: id), GetEventDispatcherTarget(), 0, &reference
        )
        guard status == noErr, let reference else {
            Log.input.error("Could not register hot key \(combo.keyCode) (status \(status))")
            return nil
        }
        references[id] = reference
        handlers[id] = handler
        combos[id] = combo
        dragTap?.combos = combos
        return Registration(id: id)
    }

    public func unregister(_ registration: Registration) {
        handlers.removeValue(forKey: registration.id)
        combos.removeValue(forKey: registration.id)
        dragTap?.combos = combos
        if let reference = references.removeValue(forKey: registration.id) {
            UnregisterEventHotKey(reference)
        }
    }

    public func unregisterAll() {
        for reference in references.values { UnregisterEventHotKey(reference) }
        references.removeAll()
        handlers.removeAll()
        combos.removeAll()
        dragTap?.combos = [:]
    }

    /// While AraUtils itself is the source of a drag, AppKit's drag loop takes its hot key events
    /// and they are lost. Between these two calls an event tap catches the registered shortcuts
    /// first. Needs Accessibility; without it nothing changes.
    public func beginOwnDrag() {
        guard dragTap == nil else { return }
        let tap = DragKeyTap { id, time in MainActor.assumeIsolated { HotkeyCenter.shared.dispatch(id: id, at: time) } }
        tap.combos = combos
        guard tap.start() else { return }
        dragTap = tap
    }

    public func endOwnDrag() {
        dragTap?.stop()
        dragTap = nil
    }

    fileprivate func dispatch(id: UInt32, at time: TimeInterval) {
        handlers[id]?(time)
    }

    private func installEventHandlerIfNeeded() {
        guard eventHandler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetEventDispatcherTarget(), hotkeyEventHandler, 1, &spec, nil, &eventHandler)
    }

    private static func carbonModifiers(_ modifiers: Modifiers) -> UInt32 {
        var result = 0
        if modifiers.contains(.command) { result |= cmdKey }
        if modifiers.contains(.option) { result |= optionKey }
        if modifiers.contains(.control) { result |= controlKey }
        if modifiers.contains(.shift) { result |= shiftKey }
        return UInt32(result)
    }
}

/// Carbon delivers hot key events on the main thread.
private func hotkeyEventHandler(
    _ call: EventHandlerCallRef?, _ event: EventRef?, _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
        MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID
    )
    guard status == noErr else { return status }
    let now = ProcessInfo.processInfo.systemUptime
    let id = hotKeyID.id
    MainActor.assumeIsolated { HotkeyCenter.shared.dispatch(id: id, at: now) }
    return noErr
}

/// An active tap on a thread of its own that takes the registered shortcuts while AraUtils drags.
/// Only those keys are taken; everything else passes unchanged.
private final class DragKeyTap: @unchecked Sendable {
    private let lock = NSLock()
    private var registered: [UInt32: KeyCombo] = [:]
    private var tap: CFMachPort?
    private var runLoop: CFRunLoop?
    private let deliver: @Sendable (UInt32, TimeInterval) -> Void

    init(deliver: @escaping @Sendable (UInt32, TimeInterval) -> Void) { self.deliver = deliver }

    var combos: [UInt32: KeyCombo] {
        get { lock.withLock { registered } }
        set { lock.withLock { registered = newValue } }
    }

    func start() -> Bool {
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
        guard let port = CGEvent.tapCreate(
            tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: dragKeyTapCallback, userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            Log.input.error("Could not create the key tap for a drag")
            return false
        }
        lock.withLock { tap = port }
        nonisolated(unsafe) let unsafePort = port
        let thread = Thread { [self] in
            guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, unsafePort, 0), let current = CFRunLoopGetCurrent() else { return }
            CFRunLoopAddSource(current, source, .commonModes)
            lock.withLock { runLoop = current }
            CFRunLoopRun()
        }
        thread.name = "app.arautils.drag-key-tap"
        thread.qualityOfService = .userInteractive
        thread.start()
        return true
    }

    func stop() {
        lock.withLock {
            if let tap {
                CGEvent.tapEnable(tap: tap, enable: false)
                CFMachPortInvalidate(tap)
            }
            if let runLoop { CFRunLoopStop(runLoop) }
            tap = nil
            runLoop = nil
        }
    }

    /// Returns whether the event was a registered shortcut, which is then delivered and taken.
    fileprivate func handle(_ event: CGEvent) -> Bool {
        let keyCode = UInt32(event.getIntegerValueField(.keyboardEventKeycode))
        let modifiers = Modifiers(event.flags)
        guard let id = combos.first(where: { $0.value.keyCode == keyCode && $0.value.modifiers == modifiers })?.key else { return false }
        let time = ProcessInfo.processInfo.systemUptime
        let deliver = self.deliver
        DispatchQueue.main.async { deliver(id, time) }
        return true
    }

    fileprivate func reenable() { lock.withLock { tap.map { CGEvent.tapEnable(tap: $0, enable: true) } } }
}

private func dragKeyTapCallback(
    _ proxy: CGEventTapProxy, _ type: CGEventType, _ event: CGEvent, _ userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let userInfo else { return Unmanaged.passUnretained(event) }
    let tap = Unmanaged<DragKeyTap>.fromOpaque(userInfo).takeUnretainedValue()
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        tap.reenable()
        return Unmanaged.passUnretained(event)
    }
    return tap.handle(event) ? nil : Unmanaged.passUnretained(event)
}
