import AraCore
import CoreGraphics
import Foundation

public extension Modifiers {
    init(_ flags: CGEventFlags) {
        var result: Modifiers = []
        if flags.contains(.maskCommand) { result.insert(.command) }
        if flags.contains(.maskAlternate) { result.insert(.option) }
        if flags.contains(.maskControl) { result.insert(.control) }
        if flags.contains(.maskShift) { result.insert(.shift) }
        self = result
    }
}

/// Reports modifier key changes system-wide.
///
/// Hot keys cannot express "a modifier was released", so this listens for `flagsChanged` events
/// with a listen-only event tap on its own thread. The tap never blocks or alters input. It needs
/// the Accessibility permission. The system can drop these events, so callers must also consult
/// `ModifierWatcher.current`, which reads the physical state directly.
public final class ModifierWatcher: @unchecked Sendable {
    private let handler: @MainActor (Modifiers) -> Void
    private let lock = NSLock()
    private var tap: CFMachPort?
    private var runLoop: CFRunLoop?

    public init(handler: @escaping @MainActor (Modifiers) -> Void) {
        self.handler = handler
    }

    /// The modifiers physically held right now.
    public static var current: Modifiers {
        Modifiers(CGEventSource.flagsState(.combinedSessionState))
    }

    /// Starts listening. Returns false when the tap cannot be created (no Accessibility permission).
    @discardableResult
    public func start() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard tap == nil else { return true }
        let mask = CGEventMask(1 << CGEventType.flagsChanged.rawValue)
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly,
            eventsOfInterest: mask, callback: modifierTapCallback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            Log.input.error("Could not create the modifier event tap")
            return false
        }
        tap = port
        nonisolated(unsafe) let unsafePort = port
        // Keeps the watcher alive until the run loop has ended: a callback may be under way when
        // `stop()` is called.
        let thread = Thread { [self] in
            guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, unsafePort, 0) else { return }
            guard let current = CFRunLoopGetCurrent() else { return }
            CFRunLoopAddSource(current, source, .commonModes)
            setRunLoop(current)
            CFRunLoopRun()
        }
        thread.name = "app.arautils.modifier-tap"
        thread.qualityOfService = QualityOfService.userInteractive
        thread.start()
        return true
    }

    public func stop() {
        lock.lock()
        defer { lock.unlock() }
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let runLoop { CFRunLoopStop(runLoop) }
        tap = nil
        runLoop = nil
    }

    /// Turns the tap back on after the system disabled it (timeouts, sleep, screen lock).
    public func reenable() {
        lock.lock()
        defer { lock.unlock() }
        if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
    }

    private func setRunLoop(_ runLoop: CFRunLoop) {
        lock.lock()
        self.runLoop = runLoop
        lock.unlock()
    }

    fileprivate func received(_ type: CGEventType, flags: CGEventFlags) {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            reenable()
        case .flagsChanged:
            let modifiers = Modifiers(flags)
            let handler = self.handler
            DispatchQueue.main.async { handler(modifiers) }
        default:
            break
        }
    }
}

private func modifierTapCallback(
    proxy: CGEventTapProxy, type: CGEventType, event: CGEvent, userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    if let userInfo {
        Unmanaged<ModifierWatcher>.fromOpaque(userInfo).takeUnretainedValue().received(type, flags: event.flags)
    }
    return Unmanaged.passUnretained(event)
}
