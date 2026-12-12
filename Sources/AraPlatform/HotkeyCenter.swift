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
        return Registration(id: id)
    }

    public func unregister(_ registration: Registration) {
        handlers.removeValue(forKey: registration.id)
        if let reference = references.removeValue(forKey: registration.id) {
            UnregisterEventHotKey(reference)
        }
    }

    public func unregisterAll() {
        for reference in references.values { UnregisterEventHotKey(reference) }
        references.removeAll()
        handlers.removeAll()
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
