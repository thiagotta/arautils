import CoreGraphics
import AraCore
import Foundation
import Testing
@testable import CaptureCore

private func combo(_ code: UInt32, _ modifiers: Modifiers) -> KeyCombo { KeyCombo(keyCode: code, modifiers: modifiers) }

@Suite struct CaptureSettingsTests {
    @Test func startsWithTheDefaults() {
        let settings = CaptureSettings(reading: { _ in nil })
        #expect(settings == CaptureSettings())
        #expect(settings.shortcuts == [
            .area: combo(19, [.command, .shift]), .fullScreen: combo(18, [.command, .shift]), .text: combo(19, [.control, .command, .shift]),
        ])
        #expect(settings.destination == .copy && settings.folder == nil)
        #expect(settings.showsMagnifier && !settings.adjustsBeforeCapturing && settings.previousArea == nil)
    }

    @Test func survivesBeingStored() {
        var settings = CaptureSettings()
        settings.setShortcut(nil, for: .fullScreen)
        settings.setShortcut(combo(18, [.command, .shift]), for: .area)
        settings.destination = .copyAndSave
        settings.folder = "/Users/someone/Desktop"
        let stored = settings.stored
        #expect(CaptureSettings(reading: { stored[$0] }) == settings)
        settings.folder = nil
        let again = settings.stored
        #expect(CaptureSettings(reading: { again[$0] }) == settings)
        settings.showsMagnifier = false
        settings.adjustsBeforeCapturing = true
        settings.previousArea = PreviousArea(display: 3, rect: CGRect(x: 10, y: 20.5, width: 300, height: 200))
        settings.setShortcut(combo(21, [.command, .shift]), for: .previousArea)
        let precise = settings.stored
        #expect(CaptureSettings(reading: { precise[$0] }) == settings)
    }

    @Test func damagedValuesBecomeTheDefault() {
        let damaged: [String: Any] = [
            "capture.shortcut.area.keyCode": 4000, "capture.shortcut.area.modifiers": "x",
            "capture.shortcut.fullScreen.keyCode": 18, "capture.shortcut.fullScreen.modifiers": 8,
            "capture.destination": "upload", "capture.folder": 7,
            "capture.magnifier": "yes", "capture.adjustsBeforeCapturing": 3, "capture.previousArea": "here",
            "capture.shortcut.previousArea.keyCode": 1, "capture.shortcut.previousArea.modifiers": 0,
        ]
        #expect(CaptureSettings(reading: { damaged[$0] }) == CaptureSettings())
        #expect(CaptureSettings(reading: { $0 == "capture.folder" ? "relative" : nil }).folder == nil)
    }

    @Test func neverTwoCapturesOnOneShortcut() {
        let stored: [String: Any] = ["capture.shortcut.area.keyCode": 18, "capture.shortcut.area.modifiers": 9]
        #expect(CaptureSettings(reading: { stored[$0] }).shortcuts == [.area: combo(18, [.command, .shift]), .text: combo(19, [.control, .command, .shift])])
    }

    @Test func shortcutRules() {
        func problem(_ code: UInt32, _ modifiers: Modifiers) -> CaptureShortcutRules.Problem? {
            CaptureShortcutRules.problem(
                with: combo(code, modifiers), for: .area, others: CaptureSettings.defaultShortcuts, letterKeys: [8],
                system: [combo(21, [.command, .shift])]
            )
        }
        #expect(problem(19, [.command, .shift]) == nil, "its own")
        #expect(problem(19, .shift) == .needsModifier && problem(19, []) == .needsModifier)
        #expect(problem(18, [.command, .shift]) == .usedFor(.fullScreen))
        #expect(problem(21, [.command, .shift]) == .usedByMacOS && problem(21, [.command, .shift, .control]) == nil)
        #expect(problem(8, .command) == .everyday && problem(8, [.command, .shift]) == nil && problem(8, .control) == nil)
        #expect(CaptureShortcutRules.isMacOSScreenshot(combo(21, [.command, .shift, .control])))
        #expect(!CaptureShortcutRules.isMacOSScreenshot(combo(49, .command)))
    }

    @Test func filesAreNamedAfterTheTime() throws {
        let zone = try #require(TimeZone(identifier: "America/Denver"))
        let date = try #require(ISO8601DateFormatter().date(from: "2026-12-14T21:41:37Z"))
        #expect(CaptureFileName.name(at: date, timeZone: zone) == "Screenshot 2026-12-14 at 14.41.37.png")
        #expect(CaptureFileName.name(at: date, attempt: 2, timeZone: zone) == "Screenshot 2026-12-14 at 14.41.37 (2).png")
        let early = try #require(ISO8601DateFormatter().date(from: "2027-01-02T10:04:05Z"))
        #expect(CaptureFileName.name(at: early, timeZone: zone) == "Screenshot 2027-01-02 at 03.04.05.png")
    }

    @Test func whatTheUserIsTold() {
        func result(_ destination: CaptureDestination, _ copied: Bool, _ saved: Bool) -> CaptureNotice {
            .result(destination, copied: copied, saved: saved, folder: "Screenshots")
        }
        #expect(result(.copy, true, false).text == "Copied")
        #expect(result(.save, false, true).text == "Saved to Screenshots")
        #expect(result(.copyAndSave, true, true).text == "Copied and saved to Screenshots")
        #expect(result(.save, true, false).text == "Could not save to Screenshots. Copied instead.")
        #expect(result(.copyAndSave, true, false).text == "Copied, but could not save to Screenshots.")
        #expect(result(.save, true, false).isProblem && !result(.save, false, true).isProblem)
        #expect(result(.copy, false, false) == .notCopied && result(.copyAndSave, false, false) == .lost && result(.save, false, false) == .lost)
    }
}
