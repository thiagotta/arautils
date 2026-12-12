import AppKit
import AraCore

/// Looks at the keys before the search field does, only while searching.
///
/// The modifier that opened the switcher may still be down when the user starts typing, and would
/// turn letters into "©" or into commands. ⌘ shortcuts must not reach AraUtils' own menu either:
/// ⌘Q would quit it.
@MainActor
final class SearchKeyboard {
    private weak var window: NSWindow?
    private var monitor: Any?
    /// Modifiers held since before the search. They mean nothing until they are let go.
    private(set) var held: NSEvent.ModifierFlags = []
    /// Whether nothing was typed yet: the key that started the search may still be repeating.
    private var isFresh = true

    func start(in window: NSWindow, held: Modifiers) {
        stop()
        self.window = window
        self.held = Self.flags(held)
        isFresh = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self] event in
            // The monitor runs on the main thread.
            nonisolated(unsafe) let incoming = event
            nonisolated(unsafe) var result: NSEvent? = event
            MainActor.assumeIsolated {
                guard let self, self.window?.isKeyWindow == true else { return }
                result = self.handle(incoming)
            }
            return result
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        held = []
    }

    /// The event as the search field should get it, or nil when it should not.
    func handle(_ event: NSEvent) -> NSEvent? {
        switch event.type {
        case .flagsChanged:
            // A modifier of the session that goes down again was up in between.
            if let own = Self.modifier(of: event.keyCode), held.contains(own) { held.remove(own) }
            held.formIntersection(event.modifierFlags)
            return event
        case .keyDown:
            if isFresh, event.isARepeat { return nil }
            isFresh = false
        case .keyUp:
            break
        default:
            return event
        }
        held.formIntersection(event.modifierFlags)
        guard let event = held.isEmpty ? event : Self.removing(held, from: event) else { return nil }
        guard event.modifierFlags.contains(.command) else { return event }
        if Self.editingKeys.contains(event.keyCode) { return event }
        if event.type == .keyDown { edit(event) }
        return nil
    }

    /// ⌘ with delete or an arrow, which move and delete in the text.
    private static let editingKeys: Set<UInt16> = [51, 117, 123, 124]

    private func edit(_ event: NSEvent) {
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        let action: Selector? = switch (Self.commandLetter(of: event), modifiers) {
        case ("a", .command): #selector(NSText.selectAll(_:))
        case ("c", .command): #selector(NSText.copy(_:))
        case ("v", .command): #selector(NSText.paste(_:))
        case ("x", .command): #selector(NSText.cut(_:))
        case ("z", .command): Selector(("undo:"))
        case ("z", [.command, .shift]): Selector(("redo:"))
        default: nil
        }
        if let action { window?.firstResponder?.tryToPerform(action, with: nil) }
    }

    /// What the key means together with ⌘, which layouts without Latin letters treat differently.
    static func commandLetter(of event: NSEvent) -> String? {
        (event.characters(byApplyingModifiers: .command) ?? event.charactersIgnoringModifiers)?.lowercased()
    }

    /// The same key without these modifiers, typing what it types without them.
    static func removing(_ modifiers: NSEvent.ModifierFlags, from event: NSEvent) -> NSEvent? {
        var characters = event.charactersIgnoringModifiers ?? ""
        if let copy = event.cgEvent?.copy() {
            copy.flags.subtract(CGEventFlags(rawValue: UInt64(modifiers.rawValue)))
            characters = NSEvent(cgEvent: copy)?.characters ?? characters
        }
        return NSEvent.keyEvent(
            with: event.type, location: event.locationInWindow, modifierFlags: event.modifierFlags.subtracting(modifiers),
            timestamp: event.timestamp, windowNumber: event.windowNumber, context: nil, characters: characters,
            charactersIgnoringModifiers: event.charactersIgnoringModifiers ?? "", isARepeat: event.isARepeat, keyCode: event.keyCode
        )
    }

    private static func flags(_ modifiers: Modifiers) -> NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if modifiers.contains(.command) { flags.insert(.command) }
        if modifiers.contains(.option) { flags.insert(.option) }
        if modifiers.contains(.control) { flags.insert(.control) }
        if modifiers.contains(.shift) { flags.insert(.shift) }
        return flags
    }

    private static func modifier(of keyCode: UInt16) -> NSEvent.ModifierFlags? {
        switch keyCode {
        case 54, 55: .command
        case 58, 61: .option
        case 59, 62: .control
        case 56, 60: .shift
        default: nil
        }
    }
}
