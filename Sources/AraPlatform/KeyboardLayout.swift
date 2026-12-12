import AraCore
import Carbon.HIToolbox
import Foundation

/// Finds the key that types a letter, so that letter shortcuts follow what is printed on the keys
/// rather than their position on a US keyboard.
@MainActor
public enum KeyboardLayout {
    /// The letters of the layout last read. The layout is identified again at each use, which costs
    /// next to nothing; change notifications are held back for apps that are not active, and
    /// AraUtils never is.
    private static var cache: (layout: String, keys: [Character: UInt32])?

    /// Positions on a US keyboard, used when the layout cannot be read.
    private static let fallback: [Character: UInt32] = [
        "w": UInt32(kVK_ANSI_W), "m": UInt32(kVK_ANSI_M), "f": UInt32(kVK_ANSI_F), "h": UInt32(kVK_ANSI_H),
        "q": UInt32(kVK_ANSI_Q),
    ]

    /// The key code that types this lowercase letter without modifiers.
    public static func keyCode(for letter: Character) -> UInt32? {
        // Layouts without Latin letters have an ASCII-capable companion, which is also what ⌘
        // shortcuts use.
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyInputSourceID)
        else { return fallback[letter] }
        let layout = Unmanaged<CFString>.fromOpaque(property).takeUnretainedValue() as String
        if cache?.layout != layout { cache = (layout, read(source)) }
        return cache?.keys[letter] ?? fallback[letter]
    }

    private static func read(_ source: TISInputSource) -> [Character: UInt32] {
        guard let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return [:] }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        return data.withUnsafeBytes { bytes in
            guard let layout = bytes.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return [:] }
            var map: [Character: UInt32] = [:]
            for code in UInt16(0)..<128 {
                var deadKeys: UInt32 = 0
                var length = 0
                var characters = [UniChar](repeating: 0, count: 4)
                let status = UCKeyTranslate(
                    layout, code, UInt16(kUCKeyActionDown), 0, UInt32(LMGetKbdType()),
                    OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKeys, characters.count, &length, &characters
                )
                guard status == noErr, length == 1, let scalar = Unicode.Scalar(characters[0]) else { continue }
                let character = Character(scalar)
                if character.isLetter, map[character] == nil { map[character] = UInt32(code) }
            }
            return map
        }
    }
}
