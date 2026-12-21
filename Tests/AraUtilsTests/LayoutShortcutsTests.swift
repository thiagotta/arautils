import AraCore
import LayoutCore
import Testing
@testable import AraUtils

@MainActor private final class LayoutFixture {
    var registered: [KeyCombo: @MainActor () -> Void] = [:]
    var occupied: Set<KeyCombo> = []
    var pressed: [LayoutKey] = []
    private(set) var shortcuts: LayoutShortcuts!

    init() {
        shortcuts = LayoutShortcuts(system: .init(register: { [unowned self] combo, action in
            guard !self.occupied.contains(combo), self.registered[combo] == nil else { return nil }
            self.registered[combo] = action
            return { self.registered[combo] = nil }
        })) { [unowned self] in self.pressed.append($0) }
    }
}

@MainActor @Suite struct LayoutShortcutsTests {
    let controlOption: Modifiers = [.control, .option]

    @Test func eightKeysOnlyOnceStarted() {
        let f = LayoutFixture()
        f.shortcuts.set(controlOption)
        #expect(f.registered.isEmpty, "nothing without Accessibility")
        f.shortcuts.start(controlOption)
        #expect(f.registered.count == 8)
        f.registered[KeyCombo(keyCode: KeyCode.leftArrow, modifiers: controlOption)]?()
        f.registered[KeyCombo(keyCode: KeyCode.upArrow, modifiers: [.control, .option, .shift])]?()
        #expect(f.pressed == [LayoutKey(.left), LayoutKey(.up, otherScreen: true)])
        f.shortcuts.stop()
        #expect(f.registered.isEmpty)
    }

    @Test func otherModifiersAndOff() {
        let f = LayoutFixture()
        f.shortcuts.start(controlOption)
        f.shortcuts.set([.control, .command])
        #expect(Set(f.registered.keys) == Set(LayoutSettings.combos(for: [.control, .command])))
        f.shortcuts.set(nil)
        #expect(f.registered.isEmpty)
    }

    @Test func recordingAndExceptedAppsLetGo() {
        let f = LayoutFixture()
        f.shortcuts.start(controlOption)
        f.shortcuts.setRecording(true)
        #expect(f.registered.isEmpty)
        f.shortcuts.setRecording(false)
        f.shortcuts.setExcepted(true)
        #expect(f.registered.isEmpty)
        f.shortcuts.setExcepted(false)
        #expect(f.registered.count == 8)
    }

    @Test func keysHeldByAnotherAppAreNotedAndTheRestWork() {
        let f = LayoutFixture()
        let left = KeyCombo(keyCode: KeyCode.leftArrow, modifiers: controlOption)
        let right = KeyCombo(keyCode: KeyCode.rightArrow, modifiers: controlOption)
        f.occupied = [left, right]
        f.shortcuts.start(controlOption)
        #expect(Set(f.shortcuts.unavailable) == [left, right])
        #expect(f.registered.count == 6)
    }
}
