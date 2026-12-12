import AraCore
import Foundation
import Testing
@testable import AraUtils

@MainActor private final class Fixture {
    var systemPaused = false
    var ownPaused = false
    var keyDown = false
    var accepts = true
    var used: [KeyCombo] = []
    /// Whether everything was back in place when the new shortcut was tried.
    var wasRestoredBeforeUse = true
    private(set) var recorder: ShortcutRecorder!

    init() {
        var system = ShortcutRecorder.System()
        system.shortcuts = { [KeyCombo(keyCode: 49, modifiers: .command)] }
        system.setPaused = { [weak self] in self?.systemPaused = $0 }
        system.isKeyDown = { [weak self] _ in self?.keyDown ?? false }
        system.actionKeys = { [13, 46] }
        system.letterKeys = { [8, 12, 13] }
        recorder = ShortcutRecorder(system: system)
        recorder.setPaused = { [weak self] in self?.ownPaused = $0 }
        recorder.use = { [weak self] combo in
            guard let self else { return false }
            if self.systemPaused || self.ownPaused { self.wasRestoredBeforeUse = false }
            self.used.append(combo)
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
        f.recorder.choose(controlTab)
        #expect(f.recorder.refusal?.contains("did not accept") == true)
        f.accepts = true
        f.recorder.choose(controlTab)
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
        store.switcher.shortcut = controlTab
        store.switcher.size = .large
        store.showsMenuBarIcon = false
        let next = SettingsStore(defaults: defaults)
        #expect(next.switcher == store.switcher && next.switcher.shortcut == controlTab)
        #expect(!next.showsMenuBarIcon)
    }
}
