import AraCore
import CoreGraphics
import Foundation
import Testing
@testable import SwitcherCore

@Suite struct SwitcherSettingsTests {
    private func read(_ values: [String: Any]) -> SwitcherSettings { SwitcherSettings(reading: { values[$0] }) }

    @Test func nothingStoredMeansDefaults() {
        #expect(read([:]) == SwitcherSettings())
        #expect(SwitcherSettings().shortcut == KeyCombo(keyCode: KeyCode.tab, modifiers: .option))
    }

    @Test func everyChoiceSurvivesStoring() {
        var settings = SwitcherSettings()
        settings.shortcut = KeyCombo(keyCode: 50, modifiers: [.control, .option])
        settings.filter.showsMinimized = false
        settings.filter.showsHiddenApps = false
        settings.filter.showsOtherDesktops = false
        settings.size = .large
        settings.showDelay = 0.3
        #expect(read(settings.stored) == settings)
        #expect(PropertyListSerialization.propertyList(settings.stored, isValidFor: .binary))
    }

    @Test func nonsenseBecomesTheDefault() {
        let code = "switcher.shortcut.keyCode", modifiers = "switcher.shortcut.modifiers"
        #expect(read([code: 48, modifiers: 0]) == SwitcherSettings(), "nothing to hold")
        #expect(read([code: 48]) == SwitcherSettings())
        #expect(read([code: -1, modifiers: 2]) == SwitcherSettings())
        #expect(read([code: 48, modifiers: 999]) == SwitcherSettings())
        #expect(read([code: 48, modifiers: 1]) == SwitcherSettings(), "⌘⇥ never reaches AraUtils")
        #expect(read([code: 9999, modifiers: 2]) == SwitcherSettings(), "no such key")
        #expect(read([code: 48, modifiers: 18]) == SwitcherSettings(), "no such modifier")
        #expect(read(["switcher.size": "huge", "switcher.showDelay": 60.0, "switcher.shows.minimized": "x"]) == SwitcherSettings())
    }

    @Test func shortcutsThatCannotWorkAreRefused() {
        func problem(_ code: UInt32, _ modifiers: Modifiers) -> ShortcutRules.Problem? {
            ShortcutRules.problem(
                with: KeyCombo(keyCode: code, modifiers: modifiers), actionKeys: [13], letterKeys: [8, 13],
                system: [KeyCombo(keyCode: 49, modifiers: .command), KeyCombo(keyCode: 20, modifiers: [.command, .shift])]
            )
        }
        #expect(problem(48, .option) == nil)
        #expect(problem(48, [.control, .option]) == nil)
        #expect(problem(48, []) == .needsModifier)
        #expect(problem(48, .shift) == .needsModifier)
        #expect(problem(48, [.option, .shift]) == .includesShift)
        #expect(problem(13, .option) == .usedInSwitcher)
        #expect(problem(KeyCode.leftArrow, .option) == .usedInSwitcher)
        #expect(problem(49, .command) == .usedByMacOS(KeyCombo(keyCode: 49, modifiers: .command)))
        #expect(problem(20, .command) == .usedByMacOS(KeyCombo(keyCode: 20, modifiers: [.command, .shift])), "⇧ steps back")
        #expect(problem(8, .command) == .everyday)
        #expect(problem(8, [.command, .option]) == nil)
        #expect(problem(8, .option) == nil)
        #expect(problem(49, .option) == nil)
        #expect(problem(48, .command) == .usedByMacOS(KeyCombo(keyCode: 48, modifiers: .command)))
    }

    @Test func keysInsideTheSwitcherThatMacOSMayKeep() {
        let system: Set = [KeyCombo(keyCode: 46, modifiers: .command), KeyCombo(keyCode: KeyCode.leftArrow, modifiers: .control)]
        func contested(_ modifiers: Modifiers) -> [UInt32] {
            ShortcutRules.contested(by: KeyCombo(keyCode: 50, modifiers: modifiers), actionKeys: [13, 46], system: system).map(\.keyCode)
        }
        #expect(contested(.command) == [46])
        #expect(contested(.control) == [KeyCode.leftArrow])
        #expect(contested(.option).isEmpty)
    }

    @Test func filterJudgesMinimisedWindowsOnlyByThat() {
        var window = WindowSnapshot(id: WindowID(1), pid: 1, appName: "A", title: "", otherSpace: .desktop(2))
        var filter = WindowFilter()
        #expect(filter.admits(window))
        filter.showsOtherDesktops = false
        #expect(!filter.admits(window))
        window.isMinimized = true
        #expect(filter.admits(window), "it comes back on the current desktop")
        filter.showsMinimized = false
        #expect(!filter.admits(window))
        window.isMinimized = false
        window.otherSpace = .fullscreen
        #expect(!filter.admits(window))
        window.otherSpace = nil
        window.isAppHidden = true
        #expect(filter.admits(window))
        filter.showsHiddenApps = false
        #expect(!filter.admits(window))
    }

    @Test func sizesShrinkToFit() {
        let screen = CGSize(width: 1512, height: 944)
        func slot(_ size: SwitcherSettings.Size, _ count: Int) -> CGFloat {
            TileLayout.compute(aspectRatios: Array(repeating: 1.5, count: count), visibleSize: screen, metrics: TileMetrics(size: size)).slotHeight
        }
        #expect(slot(.small, 4) == 88)
        #expect(slot(.medium, 4) == 112)
        #expect(slot(.large, 4) == 160)
        #expect(slot(.large, 60) == 72)
        #expect(TileMetrics(size: .medium) == TileMetrics())
    }

    @Test func symbolsFollowTheSystemOrder() {
        #expect(Modifiers([.command, .shift, .option, .control]).symbols == "⌃⌥⇧⌘")
        #expect(Modifiers([.command, .option]).spoken == "Option Command")
    }
}
