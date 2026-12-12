import AraCore
import Carbon.HIToolbox
import Foundation

/// The keyboard shortcuts macOS uses itself, such as ⌘⇥ and ⌘Space.
@MainActor
public enum SystemShortcuts {
    private static var pause: UnsafeMutableRawPointer?

    /// The ones that are switched on, as set in System Settings > Keyboard.
    public static var enabled: Set<KeyCombo> {
        var result: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&result) == noErr, let list = result?.takeRetainedValue() as? [[String: Any]] else { return [] }
        return Set(list.compactMap { entry in
            guard entry[kHISymbolicHotKeyEnabled as String] as? Bool == true,
                  let code = (entry[kHISymbolicHotKeyCode as String] as? Int).flatMap(UInt32.init(exactly:)),
                  var flags = entry[kHISymbolicHotKeyModifiers as String] as? Int
            else { return nil }
            // Function and arrow keys carry the fn flag whether or not fn is pressed. On other keys it means
            // that fn is part of the shortcut, which ours never are.
            if KeyNames.functionKeys[code] != nil || arrowKeys.contains(code) { flags &= ~fnFlag }
            guard flags & fnFlag == 0 else { return nil }
            var modifiers: Modifiers = []
            if flags & cmdKey != 0 { modifiers.insert(.command) }
            if flags & optionKey != 0 { modifiers.insert(.option) }
            if flags & controlKey != 0 { modifiers.insert(.control) }
            if flags & shiftKey != 0 { modifiers.insert(.shift) }
            return KeyCombo(keyCode: code, modifiers: modifiers)
        })
    }

    // MARK: Ones AraUtils can take over

    /// ⌘⇥ and "move focus to next window", as they are set right now, with their own number and that
    /// of their ⇧ variant. Empty when this macOS lacks the functions.
    public static var replaceable: [KeyCombo: [Int32]] {
        guard let get = PrivateSymbols.getSystemShortcut, PrivateSymbols.isSystemShortcutEnabled != nil,
              PrivateSymbols.setSystemShortcutEnabled != nil else { return [:] }
        func combo(_ id: Int32) -> KeyCombo? {
            var key: UInt16 = 0, flags: UInt32 = 0
            guard get(id, nil, &key, &flags) == 0, key < 128 else { return nil }
            var modifiers: Modifiers = []
            if flags & 0x10_0000 != 0 { modifiers.insert(.command) }
            if flags & 0x08_0000 != 0 { modifiers.insert(.option) }
            if flags & 0x04_0000 != 0 { modifiers.insert(.control) }
            if flags & 0x02_0000 != 0 { modifiers.insert(.shift) }
            return modifiers.isEmpty ? nil : KeyCombo(keyCode: UInt32(key), modifiers: modifiers)
        }
        return GuardProtocol.shortcuts.reduce(into: [:]) { result, ids in
            // Without a matching ⇧ variant, stepping back would still go to macOS.
            guard let forward = combo(ids.forward), !forward.modifiers.contains(.shift),
                  combo(ids.backward) == forward.adding(.shift) else { return }
            result[forward] = [ids.forward, ids.backward]
        }
    }

    public nonisolated static func isEnabled(id: Int32) -> Bool { PrivateSymbols.isSystemShortcutEnabled?(id) ?? true }

    public nonisolated static func setEnabled(_ isEnabled: Bool, id: Int32) {
        let status = PrivateSymbols.setSystemShortcutEnabled?(id, isEnabled) ?? -1
        if status != 0 { Log.input.error("macOS shortcut \(id) could not be set to \(isEnabled) (\(status))") }
    }

    private static let arrowKeys: Set<UInt32> = [
        KeyCode.leftArrow, KeyCode.rightArrow, KeyCode.upArrow, KeyCode.downArrow,
    ]
    private static let fnFlag = 1 << 17

    /// Lets this app receive them while it is active, so a shortcut can be recorded. Needs
    /// Accessibility; without it nothing changes. Ends with the app at the latest.
    public static func setPaused(_ paused: Bool) {
        if paused, pause == nil {
            pause = PushSymbolicHotKeyMode(OptionBits(kHIHotKeyModeAllDisabled))
        } else if !paused, let token = pause {
            PopSymbolicHotKeyMode(token)
            pause = nil
        }
    }
}
