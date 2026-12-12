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
