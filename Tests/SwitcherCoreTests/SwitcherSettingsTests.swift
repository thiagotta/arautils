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
        settings.setShortcut(KeyCombo(keyCode: 50, modifiers: [.control, .option]), for: .allWindows)
        settings.setShortcut(KeyCombo(keyCode: 48, modifiers: .command), for: .activeApp)
        settings.exceptions = [
            AppException(bundleID: "a.b", name: "A"), AppException(bundleID: "c.d", name: "C", treatment: .turnsShortcutsOff),
        ]
        settings.filter.showsMinimized = false
        settings.filter.showsHiddenApps = false
        settings.filter.showsOtherDesktops = false
        settings.filter.showsAppsWithoutWindows = true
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
        #expect(read(["switcher.exceptions": [["app": ""], ["app": "a", "treatment": "x"], 3]]).exceptions.isEmpty)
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
        #expect(problem(48, .command) == nil, "unless it is among the ones macOS cannot give up")
    }

    @Test func shortcutsForFewerWindowsAreOptionalAndNeverDoubled() {
        var settings = SwitcherSettings()
        let grave = KeyCombo(keyCode: 50, modifiers: .option)
        #expect(settings.shortcuts == [.allWindows: SwitcherSettings.defaultShortcut])
        settings.setShortcut(grave, for: .screen)
        #expect(ShortcutRules.problem(with: grave, for: .activeApp, others: settings.shortcuts) == .usedFor(.screen))
        #expect(ShortcutRules.problem(with: grave, for: .screen, others: settings.shortcuts) == nil)
        var stored = settings.stored
        stored["switcher.shortcut.activeApp.keyCode"] = 50
        stored["switcher.shortcut.activeApp.modifiers"] = 2
        #expect(read(stored).shortcuts[.screen] == nil, "the first one keeps it")
        settings.setShortcut(nil, for: .screen)
        settings.setShortcut(nil, for: .allWindows)
        #expect(settings == SwitcherSettings() && read(settings.stored) == settings)
    }

    @Test func exceptedAppsAreLeftOutUnlessAskedFor() {
        var settings = SwitcherSettings()
        settings.exceptions = [
            AppException(bundleID: "a", name: "A"), AppException(bundleID: "b", name: "B", treatment: .turnsShortcutsOff),
        ]
        let filter = settings.effectiveFilter
        func window(_ app: String?) -> WindowSnapshot { WindowSnapshot(id: WindowID(1), pid: 1, appName: "", title: "", bundleID: app) }
        #expect(!filter.admits(window("a")) && !filter.admits(window("a"), for: .screen))
        #expect(filter.admits(window("a"), for: .activeApp))
        #expect(filter.admits(window("b")) && filter.admits(window(nil)))
    }

    @Test func aWindowBelongsToTheScreenWithMostOfIt() {
        let screens = [CGRect(x: 0, y: 0, width: 1000, height: 800), CGRect(x: 1000, y: -200, width: 1600, height: 1000)]
        func screen(_ x: CGFloat, _ y: CGFloat) -> Int? {
            ScreenGeometry.screen(holding: CGRect(x: x, y: y, width: 400, height: 300), among: screens)
        }
        #expect(screen(100, 100) == 0)
        #expect(screen(700, 100) == 0)
        #expect(screen(900, 100) == 1)
        #expect(screen(3000, 100) == 1, "outside both, the nearest")
        #expect(screen(-900, 100) == 0)
        #expect(ScreenGeometry.screen(holding: .zero, among: []) == nil)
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

@Suite struct LayoutModifierRuleTests {
    @Test func switcherShortcutsThatIncludeTheLayoutModifiersAreRefused() {
        let controlOptionTab = KeyCombo(keyCode: KeyCode.tab, modifiers: [.control, .option])
        #expect(ShortcutRules.problem(with: controlOptionTab, layoutModifiers: [.control, .option]) == .usedForLayout([.control, .option]))
        let all = KeyCombo(keyCode: KeyCode.tab, modifiers: [.control, .option, .command])
        #expect(ShortcutRules.problem(with: all, layoutModifiers: [.control, .option]) == .usedForLayout([.control, .option]))
        #expect(ShortcutRules.problem(with: SwitcherSettings.defaultShortcut, layoutModifiers: [.control, .option]) == nil)
        #expect(ShortcutRules.problem(with: controlOptionTab, layoutModifiers: nil) == nil)
    }
}

