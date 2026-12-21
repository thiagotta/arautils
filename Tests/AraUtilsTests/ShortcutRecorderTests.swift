import AraCore
import Foundation
import SwitcherCore
import Testing
@testable import AraUtils

@MainActor private final class Fixture {
    var systemPaused = false
    var ownPaused = false
    var keyDown = false
    var systemShortcuts: Set = [KeyCombo(keyCode: 49, modifiers: .command)]
    var replaceable: Set = [KeyCombo(keyCode: KeyCode.tab, modifiers: .command)]
    var accepts = true
    var used: [KeyCombo] = []
    var usedScope: ShortcutPurpose?
    /// Whether everything was back in place when the new shortcut was tried.
    var wasRestoredBeforeUse = true
    private(set) var recorder: ShortcutRecorder!

    init() {
        var system = ShortcutRecorder.System()
        system.shortcuts = { [weak self] in self?.systemShortcuts ?? [] }
        system.replaceable = { [weak self] in self?.replaceable ?? [] }
        system.setPaused = { [weak self] in self?.systemPaused = $0 }
        system.isKeyDown = { [weak self] _ in self?.keyDown ?? false }
        system.actionKeys = { [13, 46] }
        system.letterKeys = { [8, 12, 13] }
        recorder = ShortcutRecorder(system: system)
        recorder.setPaused = { [weak self] in self?.ownPaused = $0 }
        recorder.use = { [weak self] combo, scope in
            guard let self else { return false }
            if self.systemPaused || self.ownPaused { self.wasRestoredBeforeUse = false }
            if let combo { self.used.append(combo) }
            self.usedScope = scope
            return self.accepts
        }
    }

    var isIdle: Bool { !recorder.isRecording && !systemPaused && !ownPaused }

    @discardableResult
    func press(_ code: UInt32, _ modifiers: Modifiers, _ characters: String = "") -> Bool {
        recorder.keyPressed(KeyCombo(keyCode: code, modifiers: modifiers), characters: characters)
    }

    func wait(until condition: () -> Bool) async {
        for _ in 0..<100 where !condition() { try? await Task.sleep(for: .milliseconds(10)) }
    }
}

@MainActor @Suite struct ShortcutRecorderTests {
    private let controlTab = KeyCombo(keyCode: KeyCode.tab, modifiers: .control)

    @Test func recordingLetsGoOfTheShortcutsAndTakesThemBack() async {
        let f = Fixture()
        f.recorder.start()
        #expect(f.recorder.isRecording && f.ownPaused && f.systemPaused)
        #expect(f.press(KeyCode.tab, .control))
        await f.wait { !f.used.isEmpty }
        #expect(f.used == [controlTab])
        #expect(f.isIdle && f.wasRestoredBeforeUse)
        #expect(f.recorder.refusal == nil)
    }

    @Test func theShortcutWaitsForItsKeyToComeUp() async {
        let f = Fixture()
        f.keyDown = true
        f.recorder.start()
        f.press(KeyCode.tab, .control)
        try? await Task.sleep(for: .milliseconds(100))
        #expect(f.used.isEmpty)
        f.keyDown = false
        await f.wait { !f.used.isEmpty }
        #expect(f.used == [controlTab])
    }

    @Test func everyWayOutRestoresTheShortcuts() {
        let ways: [(String, (Fixture) -> Void)] = [
            ("Escape", { $0.press(KeyCode.escape, []) }),
            ("click or closing", { $0.recorder.cancel() }),
            ("another app", { $0.recorder.focusLost() }),
            ("⌘W", { #expect(!$0.press(13, .command, "w"), "the window still closes") }),
            ("⌘Q", { #expect(!$0.press(12, .command, "q")) }),
            ("leaving while the key is down", {
                $0.keyDown = true
                $0.press(KeyCode.tab, .control)
                $0.recorder.focusLost()
            }),
        ]
        for (name, leave) in ways {
            let f = Fixture()
            f.recorder.start()
            leave(f)
            #expect(f.isIdle, "\(name)")
            #expect(f.used.isEmpty, "\(name)")
        }
    }

    @Test func aRefusedShortcutKeepsRecordingAndSaysWhy() {
        let f = Fixture()
        f.recorder.start()
        let refused: [(UInt32, Modifiers)] = [
            (49, .command), (KeyCode.tab, []), (KeyCode.tab, [.option, .shift]), (13, .option), (8, .command),
        ]
        for (code, modifiers) in refused {
            let before = f.recorder.refusal
            f.press(code, modifiers)
            #expect(f.recorder.isRecording && f.recorder.refusal != nil && f.recorder.refusal != before)
        }
        f.recorder.cancel()
        #expect(f.recorder.refusal == nil && f.isIdle)
    }

    @Test func aShortcutMacOSDoesNotAcceptIsReported() {
        let f = Fixture()
        f.accepts = false
        f.recorder.choose(controlTab, for: .allWindows)
        #expect(f.recorder.refusal?.contains("did not accept") == true)
        f.accepts = true
        f.recorder.choose(controlTab, for: .allWindows)
        #expect(f.recorder.refusal == nil)
    }

    @Test func recordingNeedsTheWindowInFront() {
        let f = Fixture()
        f.recorder.bringToFront = { false }
        f.recorder.start()
        #expect(f.isIdle && f.recorder.refusal != nil)
    }

    @Test func losingFocusWhileTypingExplainsWhy() {
        let f = Fixture()
        f.recorder.start()
        f.recorder.modifiersChanged(.command)
        f.recorder.focusLost()
        #expect(f.isIdle && f.recorder.refusal != nil)
    }

    @Test func aShortcutCountsOnlyForWhatItWasRecordedFor() async {
        let f = Fixture()
        f.recorder.shortcuts = { [.allWindows: KeyCombo(keyCode: KeyCode.tab, modifiers: .option)] }
        f.recorder.start(.activeApp)
        f.press(KeyCode.tab, .option)
        #expect(f.recorder.refusal == "⌥⇥ is already used for all windows.")
        #expect(f.recorder.refusedScope == .activeApp && f.recorder.recording == .activeApp)
        f.press(KeyCode.tab, .control)
        await f.wait { !f.used.isEmpty }
        #expect(f.used == [controlTab] && f.usedScope == .activeApp)
    }

    @Test func goingBackToTheDefaultCannotDoubleAShortcut() {
        let f = Fixture()
        let optionTab = KeyCombo(keyCode: KeyCode.tab, modifiers: .option)
        f.recorder.shortcuts = { [.allWindows: KeyCombo(keyCode: KeyCode.tab, modifiers: .control), .activeApp: optionTab] }
        f.recorder.choose(optionTab, for: .allWindows)
        #expect(f.used.isEmpty && f.recorder.refusal == "⌥⇥ is already used for windows of the active app.")
    }

    @Test func theAppSwitcherCanBeReplacedWhenItCanBeGivenBack() async {
        let commandTab = KeyCombo(keyCode: KeyCode.tab, modifiers: .command)
        let f = Fixture()
        f.systemShortcuts = [commandTab, commandTab.adding(.shift)]
        f.recorder.start()
        f.press(KeyCode.tab, .command)
        await f.wait { !f.used.isEmpty }
        #expect(f.used == [commandTab])
        #expect(f.recorder.warning(about: commandTab) == nil)
        #expect(f.recorder.replacement(by: commandTab) == "the macOS app switcher")

        f.replaceable = []
        f.recorder.start()
        f.press(KeyCode.tab, .command)
        #expect(f.recorder.refusal == "macOS already uses ⌘⇥.")
    }

    @Test func theUtilitiesDoNotShareAShortcut() {
        let f = Fixture()
        let optionTab = KeyCombo(keyCode: KeyCode.tab, modifiers: .option), commandShiftTwo = KeyCombo(keyCode: 19, modifiers: [.command, .shift])
        f.recorder.shortcuts = { [.allWindows: optionTab, .captureArea: commandShiftTwo] }
        f.recorder.start(.captureFullScreen)
        f.press(KeyCode.tab, .option)
        #expect(f.recorder.refusal == "⌥⇥ is already used for all windows.")
        f.press(KeyCode.tab, [.option, .shift])
        #expect(f.recorder.refusal == "⌥⇥ is already used for all windows.", "⇧ steps backwards")
        f.press(19, [.command, .shift])
        #expect(f.recorder.refusal?.hasSuffix("is already used for capturing an area.") == true)
        f.recorder.cancel()
        f.recorder.start(.activeApp)
        f.press(19, .command)
        #expect(f.recorder.refusal?.hasSuffix("is already used for capturing an area.") == true, "stepping backwards would capture")
        f.recorder.cancel()
        f.recorder.choose(commandShiftTwo, for: .captureFullScreen)
        #expect(f.used.isEmpty)
    }

    @Test func capturesAllowShiftAndSayWhereMacOSCanGiveWay() async {
        let f = Fixture()
        let four = KeyCombo(keyCode: 21, modifiers: [.command, .shift])
        f.systemShortcuts = [four, KeyCombo(keyCode: 49, modifiers: .command)]
        f.recorder.start(.captureArea)
        f.press(21, [.command, .shift])
        #expect(f.recorder.refusal?.contains("Keyboard Shortcuts > Screenshots") == true)
        f.press(49, .command)
        #expect(f.recorder.refusal?.contains("macOS uses ⌘Space itself") == true && f.recorder.refusal?.contains("> Screenshots") == false)
        f.systemShortcuts = []
        f.press(21, [.command, .shift])
        await f.wait { !f.used.isEmpty }
        #expect(f.used == [four] && f.usedScope == .captureArea && f.isIdle)
    }

    @Test func aShortcutMacOSDidNotGiveIsPointedOut() {
        let f = Fixture()
        f.recorder.isUnavailable = { $0 == .screen }
        #expect(f.recorder.warning(about: controlTab, for: .screen) != nil)
        #expect(f.recorder.warning(about: controlTab, for: .activeApp) == nil)
    }

    @Test func conflictsWithMacOSArePointedOut() {
        let f = Fixture()
        #expect(f.recorder.warning(about: KeyCombo(keyCode: KeyCode.tab, modifiers: .option)) == nil)
        #expect(f.recorder.warning(about: KeyCombo(keyCode: 49, modifiers: .command))?.contains("may not work") == true)
    }

    @Test func settingsSurviveARestart() throws {
        let name = "app.arautils.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = SettingsStore(defaults: defaults)
        #expect(store.showsMenuBarIcon)
        store.switcher.setShortcut(controlTab, for: .allWindows)
        store.switcher.exceptions = [AppException(bundleID: "a.b", name: "A", treatment: .turnsShortcutsOff)]
        store.switcher.size = .large
        store.showsMenuBarIcon = false
        let next = SettingsStore(defaults: defaults)
        #expect(next.switcher == store.switcher && next.switcher.shortcut == controlTab)
        #expect(!next.showsMenuBarIcon)
    }
}

@MainActor @Suite struct LayoutRecordingTests {
    @Test func anyArrowCompletesTheModifiers() async {
        let f = Fixture()
        f.recorder.start(.layout)
        #expect(f.press(12, [.control, .command]), "a letter is ignored")
        #expect(f.recorder.isRecording && f.used.isEmpty && f.recorder.refusal == nil)
        f.press(KeyCode.downArrow, [.control, .command])
        await f.wait { !f.used.isEmpty }
        #expect(f.used == [KeyCombo(keyCode: KeyCode.leftArrow, modifiers: [.control, .command])])
        #expect(f.usedScope == .layout)
    }

    @Test(arguments: [
        (Modifiers.option, "Use at least two"),
        ([.control, .option, .shift], "Leave out ⇧"),
    ] as [(Modifiers, String)])
    func refusals(_ modifiers: Modifiers, _ start: String) {
        let f = Fixture()
        f.recorder.start(.layout)
        f.press(KeyCode.leftArrow, modifiers)
        #expect(f.recorder.refusal?.hasPrefix(start) == true)
        #expect(f.recorder.isRecording)
    }

    @Test func theSwitchersModifiersAreRefused() {
        let f = Fixture()
        f.recorder.shortcuts = { [.allWindows: KeyCombo(keyCode: KeyCode.tab, modifiers: [.control, .option])] }
        f.recorder.start(.layout)
        f.press(KeyCode.leftArrow, [.control, .option])
        #expect(f.recorder.refusal == "The switcher uses ⌃⌥ with arrow keys to move between rows.")
    }

    @Test func aSwitcherShortcutWithTheLayoutModifiersIsRefused() {
        let f = Fixture()
        f.recorder.shortcuts = { [.layout: KeyCombo(keyCode: KeyCode.leftArrow, modifiers: [.control, .option])] }
        f.recorder.start(.allWindows)
        f.press(KeyCode.tab, [.control, .option])
        #expect(f.recorder.refusal?.hasPrefix("⌃⌥ with the arrow keys arranges windows") == true)
    }

    @Test func escapeKeepsTheOldModifiers() {
        let f = Fixture()
        f.recorder.start(.layout)
        f.press(KeyCode.escape, [])
        #expect(f.isIdle && f.used.isEmpty)
    }
}

