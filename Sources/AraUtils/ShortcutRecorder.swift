import AppKit
import AraCore
import AraPlatform
import Combine
import SwitcherCore
import SwitcherPlatform

/// Records a shortcut by listening to the keyboard while the settings window is in front.
///
/// Meanwhile AraUtils and macOS let go of their own shortcuts. Every way out goes through `stop`,
/// which puts them back.
@MainActor
final class ShortcutRecorder: ObservableObject {
    /// What the recorder needs from macOS.
    @MainActor struct System {
        var shortcuts: @MainActor () -> Set<KeyCombo> = { SystemShortcuts.enabled }
        var setPaused: @MainActor (Bool) -> Void = { SystemShortcuts.setPaused($0) }
        var isKeyDown: @MainActor (UInt32) -> Bool = { CGEventSource.keyState(.combinedSessionState, key: CGKeyCode($0)) }
        var actionKeys: @MainActor () -> [UInt32] = { SwitcherKeyboard.actionKeyCodes }
        var letterKeys: @MainActor () -> Set<UInt32> = { KeyboardLayout.letterKeyCodes }
    }

    @Published private(set) var isRecording = false
    /// The modifiers down right now, while recording.
    @Published private(set) var held: Modifiers = []
    /// Why the last attempt was refused.
    @Published private(set) var refusal: String?

    /// Puts the window in front. Returns false while it is not: no keys would arrive then, and
    /// nothing would end the recording.
    var bringToFront: () -> Bool = { true }
    /// Lets go of the current shortcut, or takes it back.
    var setPaused: ((Bool) -> Void)?
    /// Tries a shortcut that passed the rules. Returns false when macOS refuses it.
    var use: ((KeyCombo) -> Bool)?

    private let system: System
    private var monitor: Any?
    private var modifiersLastHeld: TimeInterval = 0
    /// Waits for the key of an accepted shortcut to come up.
    private var release: Timer?

    init(system: System = System()) {
        self.system = system
    }

    /// A fixed state, for snapshots.
    init(isRecording: Bool, held: Modifiers = [], refusal: String? = nil) {
        system = System()
        self.isRecording = isRecording
        self.held = held
        self.refusal = refusal
    }

    func start() {
        guard !isRecording else { return }
        refusal = nil
        held = []
        modifiersLastHeld = 0
        guard bringToFront() else {
            refuse("Click this window first, then try again.")
            return
        }
        isRecording = true
        setPaused?(true)
        system.setPaused(true)
        let events: NSEvent.EventTypeMask = [.keyDown, .flagsChanged, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        monitor = NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
            let type = event.type
            let isKey = type == .keyDown || type == .flagsChanged
            let keyCode = isKey ? UInt32(event.keyCode) : 0
            let characters = type == .keyDown ? event.charactersIgnoringModifiers : nil
            let flags = event.modifierFlags
            let isRepeat = type == .keyDown && event.isARepeat
            let isConsumed = MainActor.assumeIsolated { () -> Bool in
                guard let self else { return false }
                switch type {
                case .flagsChanged:
                    self.modifiersChanged(Modifiers(flags))
                    return false
                case .keyDown:
                    return isRepeat || self.keyPressed(
                        KeyCombo(keyCode: keyCode, modifiers: Modifiers(flags)), characters: characters
                    )
                default:
                    self.cancel()
                    return false
                }
            }
            return isConsumed ? nil : event
        }
    }

    /// Ends recording without a result.
    func cancel() {
        stop()
        refusal = nil
    }

    /// Forgets an old message.
    func clear() {
        if !isRecording { refusal = nil }
    }

    /// Looks again at what macOS uses itself.
    func recheck() { objectWillChange.send() }

    /// The window is no longer in front. Right after a modifier was down, that is most likely a
    /// shortcut macOS kept for itself.
    func focusLost() {
        guard isRecording else { return }
        let wasTyping = !held.isEmpty || ProcessInfo.processInfo.systemUptime - modifiersLastHeld < 0.5
        stop()
        if wasTyping { refuse("If you pressed a shortcut that macOS uses itself, choose another.") }
    }

    /// Uses this shortcut, or says why it does not work.
    func choose(_ combo: KeyCombo) {
        refusal = nil
        if use?(combo) == false {
            refuse("macOS did not accept \(combo.display). Another app may be using it.")
        }
    }

    private func stop() {
        guard isRecording else { return }
        isRecording = false
        held = []
        release?.invalidate()
        release = nil
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        system.setPaused(false)
        setPaused?(false)
    }

    func modifiersChanged(_ modifiers: Modifiers) {
        guard release == nil else { return }
        if !modifiers.isEmpty || !held.isEmpty { modifiersLastHeld = ProcessInfo.processInfo.systemUptime }
        held = modifiers
    }

    /// Returns whether the key press was used up.
    func keyPressed(_ combo: KeyCombo, characters: String?) -> Bool {
        guard isRecording else { return false }
        // One has been accepted and its key is still down.
        guard release == nil else { return true }
        if combo == KeyCombo(keyCode: KeyCode.escape, modifiers: []) {
            cancel()
            return true
        }
        // Close, quit and settings keep their meaning.
        if combo.modifiers == .command, let characters, ["w", "q", ","].contains(characters.lowercased()) {
            cancel()
            return false
        }
        let problem = ShortcutRules.problem(
            with: combo, actionKeys: Set(system.actionKeys()), letterKeys: system.letterKeys(), system: system.shortcuts()
        )
        if let problem {
            refuse(Self.reason(problem, combo))
            return true
        }
        refusal = nil
        held = combo.modifiers
        finish(with: combo)
        return true
    }

    /// Takes the shortcut into use once its key is up. Otherwise the key still held down could
    /// open the switcher right away.
    private func finish(with combo: KeyCombo) {
        let deadline = ProcessInfo.processInfo.systemUptime + 5
        let timer = Timer(timeInterval: 0.02, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.release != nil else { return }
                if !self.system.isKeyDown(combo.keyCode) {
                    self.stop()
                    self.choose(combo)
                } else if ProcessInfo.processInfo.systemUptime > deadline {
                    self.stop()
                    self.refuse("Let go of the keys after pressing the shortcut, then try again.")
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        release = timer
    }

    private func refuse(_ reason: String) {
        refusal = reason
        // Not while testing, where there is no application.
        guard let application = NSApp else { return }
        NSAccessibility.post(
            element: application, notification: .announcementRequested,
            userInfo: [.announcement: reason, .priority: NSAccessibilityPriorityLevel.high.rawValue]
        )
    }

    // MARK: Conflicts with macOS

    /// The shortcut of macOS that gets in the way of one already in use. Both the user and an
    /// update of macOS can switch such shortcuts on later.
    func conflict(of shortcut: KeyCombo) -> KeyCombo? {
        guard case .usedByMacOS(let used) = ShortcutRules.problem(with: shortcut, system: system.shortcuts()) else { return nil }
        return used
    }

    func warning(about shortcut: KeyCombo) -> String? {
        if let used = conflict(of: shortcut) {
            return "macOS uses \(used.display) too, so this may not work. Choose another, or switch it off in System Settings > Keyboard > Keyboard Shortcuts."
        }
        // Holding ⌥ is the default, and no more in danger with another key.
        guard shortcut.modifiers != SwitcherSettings.defaultShortcut.modifiers else { return nil }
        let contested = ShortcutRules.contested(by: shortcut, actionKeys: system.actionKeys(), system: system.shortcuts())
        guard !contested.isEmpty else { return nil }
        let list = contested.map(\.display).formatted(.list(type: .and).locale(Locale(identifier: "en_US")))
        return "While the switcher is open, macOS may keep \(list) for itself."
    }

    static func reason(_ problem: ShortcutRules.Problem, _ combo: KeyCombo) -> String {
        switch problem {
        case .needsModifier: "Include ⌘, ⌥ or ⌃. The switcher stays open while you hold it."
        case .includesShift: "Leave out ⇧. It steps backwards in the switcher."
        case .usedInSwitcher: "\(KeyNames.symbol(combo.keyCode)) is already used inside the switcher."
        case .usedByMacOS(let used): "macOS already uses \(used.display)."
        case .everyday: "Most apps need \(combo.display) themselves. Add ⌥ or ⌃."
        }
    }
}

private extension Modifiers {
    init(_ flags: NSEvent.ModifierFlags) {
        self = []
        if flags.contains(.command) { insert(.command) }
        if flags.contains(.option) { insert(.option) }
        if flags.contains(.control) { insert(.control) }
        if flags.contains(.shift) { insert(.shift) }
    }
}
