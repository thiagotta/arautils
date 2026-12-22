import AraCore
import CoreGraphics
import Foundation

/// Watches the left button and ⇧ system-wide, for arranging a window by dragging it.
///
/// A listen-only tap on its own thread: it never holds up or changes an event. Drag events are
/// coalesced, so that the main thread sees the latest pointer and never a backlog. Needs the
/// Accessibility permission.
public final class WindowDragTap: @unchecked Sendable {
    public enum Event: Sendable, Equatable {
        /// The button went down on this window (nil: on none).
        case pressed(window: UInt32?, at: CGPoint)
        case dragged(to: CGPoint, shift: Bool)
        case shift(Bool, at: CGPoint)
        case released(at: CGPoint)
    }

    private let handler: @MainActor (Event) -> Void
    private let lock = NSLock()
    private var tap: CFMachPort?
    private var runLoop: CFRunLoop?
    private var pending: [Event] = []
    private var draining = false
    private var isDown = false

    public init(handler: @escaping @MainActor (Event) -> Void) {
        self.handler = handler
    }

    public var isRunning: Bool {
        lock.lock()
        defer { lock.unlock() }
        return tap != nil
    }

    /// Returns false when the tap cannot be made (no Accessibility permission).
    @discardableResult
    public func start() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard tap == nil else { return true }
        let types: [CGEventType] = [.leftMouseDown, .leftMouseDragged, .leftMouseUp, .flagsChanged]
        let mask = types.reduce(CGEventMask(0)) { $0 | CGEventMask(1) << $1.rawValue }
        guard let port = CGEvent.tapCreate(
            // Annotated: a press says which window it went to.
            tap: .cgAnnotatedSessionEventTap, place: .tailAppendEventTap, options: .listenOnly,
            eventsOfInterest: mask, callback: windowDragTapCallback, userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            Log.layout.error("Could not create the window drag event tap")
            return false
        }
        tap = port
        nonisolated(unsafe) let unsafePort = port
        let thread = Thread { [self] in
            guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, unsafePort, 0), let current = CFRunLoopGetCurrent() else { return }
            CFRunLoopAddSource(current, source, .commonModes)
            setRunLoop(current)
            CFRunLoopRun()
        }
        thread.name = "app.arautils.window-drag-tap"
        thread.qualityOfService = .userInteractive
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
        pending = []
        isDown = false
    }

    private func setRunLoop(_ runLoop: CFRunLoop) {
        lock.lock()
        self.runLoop = runLoop
        lock.unlock()
    }

    fileprivate func received(_ type: CGEventType, event: CGEvent) {
        let shift = event.flags.contains(.maskShift)
        let point = event.location
        let item: Event?
        lock.lock()
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            item = nil
        case .leftMouseDown:
            isDown = true
            let window = CGWindowID(truncatingIfNeeded: event.getIntegerValueField(.mouseEventWindowUnderMousePointer))
            item = .pressed(window: window == 0 ? nil : window, at: point)
        case .leftMouseDragged:
            item = isDown ? .dragged(to: point, shift: shift) : nil
        case .leftMouseUp:
            item = isDown ? .released(at: point) : nil
            isDown = false
        case .flagsChanged:
            item = isDown ? .shift(shift, at: CGEvent(source: nil)?.location ?? point) : nil
        default:
            item = nil
        }
        guard let item else { return lock.unlock() }
        // The newest pointer replaces one the main thread has not seen yet.
        if case .dragged = item, case .dragged? = pending.last { pending[pending.count - 1] = item } else { pending.append(item) }
        let schedule = !draining
        draining = true
        lock.unlock()
        if schedule { DispatchQueue.main.async { MainActor.assumeIsolated { self.drain() } } }
    }

    @MainActor private func drain() {
        lock.lock()
        let events = pending
        pending = []
        draining = false
        lock.unlock()
        events.forEach(handler)
    }
}

private func windowDragTapCallback(
    proxy: CGEventTapProxy, type: CGEventType, event: CGEvent, userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    if let userInfo {
        Unmanaged<WindowDragTap>.fromOpaque(userInfo).takeUnretainedValue().received(type, event: event)
    }
    return Unmanaged.passUnretained(event)
}
