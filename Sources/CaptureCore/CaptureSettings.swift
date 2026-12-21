import AraCore
import Foundation

/// Where captures go.
public enum CaptureDestination: String, CaseIterable, Sendable {
    case copy, save, copyAndSave

    public var copies: Bool { self != .save }
    public var saves: Bool { self != .copy }
}

/// Everything the user can adjust about capturing.
///
/// Reads and writes plain property-list values. Whatever is missing or makes no sense becomes the
/// default.
public struct CaptureSettings: Equatable, Sendable {
    /// ⌘⇧2 and ⌘⇧1, none for the previous area, ⌃⌘⇧2 for text.
    public static let defaultShortcuts: [CaptureKind: KeyCombo] = [
        .area: KeyCombo(keyCode: 19, modifiers: [.command, .shift]),
        .fullScreen: KeyCombo(keyCode: 18, modifiers: [.command, .shift]),
        .text: KeyCombo(keyCode: 19, modifiers: [.control, .command, .shift]),
    ]

    /// Any can be missing; the menu offers every capture anyway.
    public private(set) var shortcuts = CaptureSettings.defaultShortcuts
    public var destination = CaptureDestination.copy
    /// The path of the folder the user chose, or nil for Screenshots in Pictures.
    public var folder: String?
    public var showsMagnifier = true
    public var adjustsBeforeCapturing = false
    /// The area captured last; geometry only, never a picture.
    public var previousArea: PreviousArea?

    public init() {}

    public mutating func setShortcut(_ shortcut: KeyCombo?, for kind: CaptureKind) { shortcuts[kind] = shortcut }

    private enum Key {
        static func shortcut(_ kind: CaptureKind) -> (keyCode: String, modifiers: String) {
            let prefix = "capture.shortcut.\(kind.rawValue)"
            return (prefix + ".keyCode", prefix + ".modifiers")
        }
        static let destination = "capture.destination"
        static let folder = "capture.folder"
        static let magnifier = "capture.magnifier"
        static let adjusts = "capture.adjustsBeforeCapturing"
        static let previousArea = "capture.previousArea"
    }

    public init(reading value: (String) -> Any?) {
        shortcuts = [:]
        for kind in CaptureKind.allCases {
            let key = Key.shortcut(kind)
            // -1 is how a removed shortcut is stored.
            if value(key.keyCode) as? Int == -1 { continue }
            let stored: KeyCombo? = if let keyCode = value(key.keyCode) as? Int, let modifiers = value(key.modifiers) as? Int,
                let code = UInt32(exactly: keyCode), code < 128, let raw = UInt8(exactly: modifiers), raw < 16 {
                KeyCombo(keyCode: code, modifiers: Modifiers(rawValue: raw))
            } else { nil }
            shortcuts[kind] = [stored, Self.defaultShortcuts[kind]].compactMap { $0 }
                .first { CaptureShortcutRules.problem(with: $0, for: kind, others: shortcuts) == nil }
        }
        destination = (value(Key.destination) as? String).flatMap(CaptureDestination.init) ?? destination
        folder = (value(Key.folder) as? String).flatMap { $0.hasPrefix("/") ? $0 : nil }
        showsMagnifier = value(Key.magnifier) as? Bool ?? showsMagnifier
        adjustsBeforeCapturing = value(Key.adjusts) as? Bool ?? adjustsBeforeCapturing
        previousArea = (value(Key.previousArea) as? String).flatMap(PreviousArea.init(stored:))
    }

    public var stored: [String: Any] {
        // An empty path reads back as no folder of one's own.
        var values: [String: Any] = [
            Key.destination: destination.rawValue, Key.folder: folder ?? "", Key.magnifier: showsMagnifier,
            Key.adjusts: adjustsBeforeCapturing, Key.previousArea: previousArea?.stored ?? "",
        ]
        for kind in CaptureKind.allCases {
            let key = Key.shortcut(kind), shortcut = shortcuts[kind]
            values[key.keyCode] = shortcut.map { Int($0.keyCode) } ?? -1
            values[key.modifiers] = Int(shortcut?.modifiers.rawValue ?? 0)
        }
        return values
    }
}

/// Which key combinations can start a capture.
public enum CaptureShortcutRules {
    public enum Problem: Equatable, Sendable {
        case needsModifier
        case usedFor(CaptureKind)
        case usedByMacOS
        /// ⌘ and a letter, such as ⌘C: nearly every app needs these.
        case everyday
    }

    /// - Parameters:
    ///   - others: all capture shortcuts in use; the one for `kind` is about to be replaced.
    ///   - letterKeys: the keys that type letters, in the current keyboard layout.
    ///   - system: the shortcuts macOS uses itself.
    public static func problem(
        with combo: KeyCombo, for kind: CaptureKind, others: [CaptureKind: KeyCombo] = [:],
        letterKeys: Set<UInt32> = [], system: Set<KeyCombo> = []
    ) -> Problem? {
        if combo.modifiers.isDisjoint(with: [.command, .option, .control]) { return .needsModifier }
        if let other = CaptureKind.allCases.first(where: { $0 != kind && others[$0] == combo }) { return .usedFor(other) }
        if system.contains(combo) { return .usedByMacOS }
        if combo.modifiers == .command, letterKeys.contains(combo.keyCode) { return .everyday }
        return nil
    }

    /// Whether this is one of the shortcuts macOS has for its own screenshots, which have a page of
    /// their own in System Settings.
    public static func isMacOSScreenshot(_ combo: KeyCombo) -> Bool {
        // 3, 4, 5 and 6.
        [20, 21, 23, 22].contains(combo.keyCode) && combo.modifiers.subtracting(.control) == [.command, .shift]
    }
}

public enum CaptureFileName {
    /// "Screenshot 2026-12-14 at 14.41.37.png"; further ones in the same second end in "(2)" and so on.
    public static func name(at date: Date, attempt: Int = 1, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        func two(_ value: Int?) -> String { (value ?? 0) < 10 ? "0\(value ?? 0)" : "\(value ?? 0)" }
        let day = "\(parts.year ?? 0)-\(two(parts.month))-\(two(parts.day))"
        let time = "\(two(parts.hour)).\(two(parts.minute)).\(two(parts.second))"
        return "Screenshot \(day) at \(time)\(attempt > 1 ? " (\(attempt))" : "").png"
    }
}
