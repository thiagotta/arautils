import AraCore
import CoreGraphics
import Testing
@testable import CaptureCore

@Suite struct ReadTextTests {
    @Test func linesAreCopiedOnePerLine() {
        let read = ReadText(lines: ["Hello ", "", "World"])
        #expect(read.clipboardText == "Hello\nWorld" && read.notice == .copiedText(lines: 2))
        #expect(ReadText(lines: ["One"]).notice.text == "Copied 1 line of text")
        #expect(read.notice.text == "Copied 2 lines of text" && !read.notice.isProblem)
    }

    @Test func codesWinAndAreShownInFull() {
        let read = ReadText(lines: ["Scan me"], codes: ["https://a.example", "WIFI:S:home;;"])
        #expect(read.clipboardText == "https://a.example\nWIFI:S:home;;")
        #expect(read.notice.text == "Copied: https://a.example WIFI:S:home;;")
    }

    @Test func nothingIsAProblem() {
        #expect(ReadText().clipboardText == nil && ReadText(lines: [" "]).notice == .noText)
        #expect(CaptureNotice.noText.isProblem && CaptureNotice.noText.text == "No text found in this area.")
        #expect(CaptureNotice.notRead.isProblem)
    }

    @Test func textIsChosenLikeAnArea() {
        var machine = CaptureMachine()
        let display = DisplaySnapshot(id: 1, frame: CGRect(x: 0, y: 0, width: 100, height: 80), scale: 2)
        let effects = machine.handle(.trigger(.text, displays: [display], pointer: CGPoint(x: 5, y: 5), options: CaptureOptions()))
        #expect(effects == [.cover([display]), .setMode(.area), .freeze(session: 1, displays: [display])])
        #expect(CaptureKind.text.chooses && CaptureKind.area.chooses && !CaptureKind.fullScreen.chooses)
    }

    @Test func textHasItsOwnShortcut() {
        #expect(CaptureSettings.defaultShortcuts[.text] == KeyCombo(keyCode: 19, modifiers: [.control, .command, .shift]))
    }
}
