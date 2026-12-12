import AraCore
import AraPlatform
import SwitcherCore

/// Decides which of the switcher's shortcuts are in force: registers them, takes over those that
/// belong to macOS, lets go of all while something suspends them, and goes back when one fails.
@MainActor
final class ShortcutControl {
    /// What this needs from the keyboard and from macOS.
    struct System {
        /// Registers these and nothing else. Returns the refused ones; nothing is registered when
        /// the one for all windows is among them.
        var register: @MainActor ([SwitcherScope: KeyCombo]) -> Set<SwitcherScope>
        var unregister: @MainActor () -> Void
        /// Takes over the shortcuts of macOS among these and gives back all others. Returns false,
        /// with nothing taken, when that fails.
        var take: @MainActor (Set<KeyCombo>) -> Bool
        /// The shortcuts of macOS that can be taken over.
        var replaceable: @MainActor () -> Set<KeyCombo>
    }

    enum Suspension: Hashable { case recording, exceptedApp }

    private let system: System
    private(set) var shortcuts = SwitcherSettings().shortcuts
    private var suspensions: Set<Suspension> = []
    private(set) var isOn = false
    /// Optional shortcuts that are set but not in force, because macOS refused them.
    private(set) var unavailable: Set<SwitcherScope> = []

    init(system: System) {
        self.system = system
    }

    var isSuspended: Bool { !suspensions.isEmpty }

    /// Returns false, with everything let go, when the shortcut for all windows is not available.
    func start() -> Bool {
        isOn = true
        return engage()
    }

    func stop() {
        isOn = false
        letGo()
        suspensions.remove(.exceptedApp)
        unavailable = []
    }

    /// Changes one shortcut; nil removes it. Returns false, and keeps the old ones, when macOS
    /// refuses. `isOn` is false afterwards when not even those work any more.
    func set(_ shortcut: KeyCombo?, for scope: SwitcherScope) -> Bool {
        let old = shortcuts
        shortcuts[scope] = shortcut
        guard isOn else { return true }
        if engage(), !unavailable.contains(scope) { return true }
        shortcuts = old
        isOn = true
        _ = engage()
        return false
    }

    /// Lets go of the shortcuts for a reason, or takes them back once there is none left.
    /// `isOn` is false afterwards when they could not be had back.
    func setSuspended(_ isSuspended: Bool, _ reason: Suspension) {
        let wasSuspended = self.isSuspended
        if isSuspended { suspensions.insert(reason) } else { suspensions.remove(reason) }
        if isOn, wasSuspended != self.isSuspended { _ = engage() }
    }

    /// Another app or System Settings may have switched a shortcut of macOS on again, or with
    /// another keyboard layout one of ours may have become one. Returns whether any of ours changed.
    func recheck() -> Bool {
        guard isOn, !isSuspended, !system.take(Set(accepted.values)) else { return false }
        _ = engage()
        return true
    }

    private var accepted: [SwitcherScope: KeyCombo] { shortcuts.filter { !unavailable.contains($0.key) } }

    private func engage() -> Bool {
        guard !isSuspended else {
            letGo()
            return true
        }
        let replaceable = system.replaceable()
        unavailable = []
        if !system.take(Set(shortcuts.values)) {
            unavailable = Set(shortcuts.filter { replaceable.contains($0.value) }.keys)
        }
        if !unavailable.contains(.allWindows) { unavailable.formUnion(system.register(accepted)) }
        guard !unavailable.contains(.allWindows) else {
            isOn = false
            letGo()
            return false
        }
        // What we did not get must go on working as macOS' own.
        if !unavailable.isEmpty { _ = system.take(Set(accepted.values)) }
        return true
    }

    private func letGo() {
        system.unregister()
        _ = system.take([])
    }
}
