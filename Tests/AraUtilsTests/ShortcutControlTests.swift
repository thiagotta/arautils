import AraCore
import SwitcherCore
import Testing
@testable import AraUtils

private let optionTab = KeyCombo(keyCode: KeyCode.tab, modifiers: .option)
private let controlTab = KeyCombo(keyCode: KeyCode.tab, modifiers: .control)
private let commandTab = KeyCombo(keyCode: KeyCode.tab, modifiers: .command)
private let commandGrave = KeyCombo(keyCode: 50, modifiers: .command)

@MainActor private final class Fixture {
    var registered: [SwitcherScope: KeyCombo] = [:]
    /// Combinations macOS does not let us register.
    var occupied: Set<KeyCombo> = []
    var taken: Set<KeyCombo> = []
    var canTake = true
    var replaceable: Set = [commandTab, commandGrave]
    private(set) var control: ShortcutControl!

    init() {
        control = ShortcutControl(system: .init(
            register: { [unowned self] shortcuts in
                let refused = Set(shortcuts.filter { self.occupied.contains($0.value) }.keys)
                self.registered = refused.contains(.allWindows) ? [:] : shortcuts.filter { !refused.contains($0.key) }
                return refused
            },
            unregister: { [unowned self] in self.registered = [:] },
            take: { [unowned self] combos in
                let wanted = combos.intersection(self.replaceable)
                self.taken = self.canTake ? wanted : []
                return self.canTake || wanted.isEmpty
            },
            replaceable: { [unowned self] in self.replaceable }
        ))
    }

    /// What is taken from macOS is always exactly what is registered.
    var isConsistent: Bool { taken == Set(registered.values).intersection([commandTab, commandGrave]) }
}

@MainActor @Suite struct ShortcutControlTests {
    @Test func startsAndStops() {
        let f = Fixture()
        #expect(f.control.set(commandTab, for: .allWindows) && f.registered.isEmpty, "nothing before it starts")
        #expect(f.control.start())
        #expect(f.registered == [.allWindows: commandTab] && f.taken == [commandTab])
        f.control.stop()
        #expect(f.registered.isEmpty && f.taken.isEmpty && !f.control.isOn)
    }

    @Test func aRefusedOptionalShortcutStaysWithMacOS() {
        let f = Fixture()
        _ = f.control.set(commandGrave, for: .activeApp)
        f.occupied = [commandGrave]
        #expect(f.control.start())
        #expect(f.registered == [.allWindows: optionTab] && f.control.unavailable == [.activeApp])
        #expect(f.taken.isEmpty, "otherwise it would do nothing at all")
    }

    @Test func aRefusedChangeKeepsTheOldShortcuts() {
        let f = Fixture()
        #expect(f.control.start())
        f.occupied = [controlTab]
        #expect(!f.control.set(controlTab, for: .allWindows))
        #expect(f.control.isOn && f.registered == [.allWindows: optionTab])
        #expect(!f.control.set(controlTab, for: .screen))
        #expect(f.control.isOn && f.registered == [.allWindows: optionTab] && f.control.unavailable.isEmpty)
        f.canTake = false
        #expect(!f.control.set(commandTab, for: .allWindows))
        #expect(f.control.isOn && f.registered == [.allWindows: optionTab] && f.isConsistent)
    }

    @Test func whenTheOldShortcutIsGoneTooTheSwitcherIsOff() {
        let f = Fixture()
        #expect(f.control.start())
        f.occupied = [optionTab, controlTab]
        #expect(!f.control.set(controlTab, for: .allWindows))
        #expect(!f.control.isOn && f.registered.isEmpty && f.taken.isEmpty)
    }

    @Test func suspensionsAddUp() {
        let f = Fixture()
        _ = f.control.set(commandTab, for: .allWindows)
        _ = f.control.start()
        f.control.setSuspended(true, .recording)
        #expect(f.registered.isEmpty && f.taken.isEmpty && f.control.isOn)
        f.control.setSuspended(true, .exceptedApp)
        f.control.setSuspended(false, .recording)
        #expect(f.registered.isEmpty && f.taken.isEmpty)
        #expect(f.control.set(commandGrave, for: .activeApp), "changes count from later on")
        f.control.setSuspended(false, .exceptedApp)
        #expect(f.registered == [.allWindows: commandTab, .activeApp: commandGrave] && f.isConsistent)
    }

    @Test func startingInAnExceptedAppRegistersNothingYet() {
        let f = Fixture()
        f.control.setSuspended(true, .exceptedApp)
        #expect(f.control.start() && f.registered.isEmpty)
        f.control.setSuspended(false, .exceptedApp)
        #expect(f.registered == [.allWindows: optionTab])
    }

    @Test func aShortcutLostWhileSuspendedTurnsTheSwitcherOff() {
        let f = Fixture()
        _ = f.control.start()
        f.control.setSuspended(true, .recording)
        f.occupied = [optionTab]
        f.control.setSuspended(false, .recording)
        #expect(!f.control.isOn)
    }

    @Test func aShortcutThatBecomesMacOSOwnIsTakenLater() {
        let f = Fixture()
        f.replaceable = []
        _ = f.control.set(commandGrave, for: .activeApp)
        #expect(f.control.start() && f.taken.isEmpty)
        f.replaceable = [commandTab, commandGrave]
        #expect(!f.control.recheck() && f.taken == [commandGrave])
    }

    @Test func checkingAgainGoesOnWithWhatIsLeft() {
        let f = Fixture()
        _ = f.control.start()
        #expect(!f.control.recheck() && f.registered == [.allWindows: optionTab])
        _ = f.control.set(commandGrave, for: .activeApp)
        #expect(!f.control.recheck() && f.isConsistent)
        f.canTake = false
        #expect(f.control.recheck())
        #expect(f.control.isOn && f.control.unavailable == [.activeApp] && f.registered == [.allWindows: optionTab] && f.isConsistent)
    }
}
