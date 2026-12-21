import AraCore
import CaptureCore
import Testing
@testable import AraUtils

private let two = KeyCombo(keyCode: 19, modifiers: [.command, .shift])
private let one = KeyCombo(keyCode: 18, modifiers: [.command, .shift])
private let six = KeyCombo(keyCode: 22, modifiers: [.command, .option])
private let text = KeyCombo(keyCode: 19, modifiers: [.control, .command, .shift])

@MainActor private final class Fixture {
    var registered: [KeyCombo: @MainActor () -> Void] = [:]
    var occupied: Set<KeyCombo> = []
    var captured: [CaptureKind] = []
    private(set) var shortcuts: CaptureShortcuts!

    init() {
        shortcuts = CaptureShortcuts(system: .init(register: { [unowned self] combo, action in
            guard !self.occupied.contains(combo), self.registered[combo] == nil else { return nil }
            self.registered[combo] = action
            return { self.registered[combo] = nil }
        })) { [unowned self] in self.captured.append($0) }
    }
    var keys: Set<KeyCombo> { Set(registered.keys) }
}

@MainActor @Suite struct CaptureShortcutsTests {
    @Test func eachStartsItsCapture() {
        let f = Fixture()
        #expect(f.shortcuts.set(six, for: .area) && f.keys.isEmpty, "nothing before it starts")
        f.shortcuts.start(CaptureSettings.defaultShortcuts)
        #expect(f.keys == [one, two, text])
        f.registered[one]?()
        f.registered[two]?()
        f.registered[text]?()
        #expect(f.captured == [.fullScreen, .area, .text])
        f.shortcuts.stop()
        #expect(f.keys.isEmpty)
    }

    @Test func aRemovedOneIsLetGoAtOnce() {
        let f = Fixture()
        f.shortcuts.start(CaptureSettings.defaultShortcuts)
        #expect(f.shortcuts.set(nil, for: .fullScreen) && f.keys == [two, text])
        #expect(f.shortcuts.set(one, for: .fullScreen) && f.keys == [one, two, text])
    }

    @Test func aRefusedOneKeepsTheOldOne() {
        let f = Fixture()
        f.shortcuts.start(CaptureSettings.defaultShortcuts)
        f.occupied = [six]
        #expect(!f.shortcuts.set(six, for: .area))
        #expect(f.keys == [one, two, text] && f.shortcuts.unavailable.isEmpty && f.shortcuts.shortcuts[.area] == two)
    }

    @Test func whatMacOSRefusesAtTheStartIsNamedAndTheOtherWorks() {
        let f = Fixture()
        f.occupied = [two]
        f.shortcuts.start(CaptureSettings.defaultShortcuts)
        #expect(f.keys == [one, text] && f.shortcuts.unavailable == [.area])
    }

    @Test func recordingLetsGoOfBoth() {
        let f = Fixture()
        f.shortcuts.start(CaptureSettings.defaultShortcuts)
        f.shortcuts.setRecording(true)
        #expect(f.keys.isEmpty && f.shortcuts.unavailable.isEmpty)
        f.shortcuts.setRecording(false)
        #expect(f.keys == [one, two, text])
    }

    @Test func theMenuNamesTheKeys() {
        #expect(KeyCombo(keyCode: KeyCode.tab, modifiers: .option).menuKey == "\t")
        #expect(KeyCombo(keyCode: 49, modifiers: .option).menuKey == " ")
        #expect(KeyCombo(keyCode: 96, modifiers: []).menuKey == "\u{F708}", "F5")
        #expect(KeyCombo(keyCode: KeyCode.upArrow, modifiers: .option).menuKey == nil)
        #expect(two.menuKey?.count == 1)
    }

    @Test func thePreviousAreaHasNoShortcutUntilOneIsChosen() {
        let f = Fixture()
        f.shortcuts.start(CaptureSettings.defaultShortcuts)
        #expect(f.keys == [one, two, text])
        #expect(f.shortcuts.set(six, for: .previousArea) && f.keys == [one, two, text, six])
        f.registered[six]?()
        #expect(f.captured == [.previousArea])
    }
}
