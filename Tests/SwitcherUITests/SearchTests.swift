import AppKit
import AraCore
import SwitcherCore
import Testing
@testable import SwitcherUI

private let screen = CGSize(width: 1400, height: 900)

@MainActor private func content(_ count: Int) -> SwitcherContentView {
    let view = SwitcherContentView(backgroundStyle: .opaque, icon: { _ in nil })
    view.show(items: SwitcherFixtures.windows(count), selection: count > 1 ? 1 : 0, visibleSize: screen)
    return view
}

@MainActor @Suite struct SearchPanelTests {
    /// Where a tile is, measured from the top edge and the middle of the panel, which are what the
    /// panel controller keeps in place.
    private func place(_ index: Int, in view: SwitcherContentView) -> NSPoint {
        let center = view.center(ofTile: index)
        return NSPoint(x: center.x - view.frame.width / 2, y: view.frame.height - center.y)
    }

    @Test(arguments: [1, 2, 5, 14, 40, 160]) func nothingMovesWhenTheSearchStarts(count: Int) {
        let view = content(count)
        let before = (0..<count).map { place($0, in: view) }
        let height = view.frame.height
        view.beginSearch(includesTabs: true, maximumHeight: (height + screen.height * 0.8) / 2 + view.searchFieldSpace)
        for (index, old) in before.enumerated() {
            let new = place(index, in: view)
            #expect(abs(new.x - old.x) <= 1 && abs(new.y - old.y - view.searchFieldSpace) <= 1, "tile \(index): \(old) \(new)")
        }
        #expect(view.frame.width >= 640 && abs(view.frame.height - height - view.searchFieldSpace) <= 1)
    }

    @Test func theWidthStaysAndTheHeightFollows() {
        let view = content(14)
        let start = view.beginSearch(includesTabs: true, maximumHeight: 700)
        var heights: [CGFloat] = []
        for query in ["r", "report", "xyzzy", ""] {
            let results = WindowSearch.run(query, windows: SwitcherFixtures.windows(14), tabs: SwitcherFixtures.tabs)
            let size = view.show(results, selection: results.best ?? (results.count > 0 ? 0 : nil))
            #expect(size.width == start.width && size.height <= 700)
            heights.append(size.height)
        }
        #expect(heights[1] < start.height && heights[2] < heights[1] && heights[3] == start.height)
    }

    @Test func rowsCanBeClickedAndReachedFromTiles() {
        let view = content(14)
        view.beginSearch(includesTabs: true, maximumHeight: 900)
        let results = WindowSearch.run("report", windows: SwitcherFixtures.windows(14), tabs: SwitcherFixtures.tabs)
        #expect(results.windows.count == 1 && results.tabs.count == 5)
        view.show(results, selection: 0)
        #expect(view.index(from: 0, movingRows: 1) == 1 && view.index(from: 1, movingRows: 1) == 2 && view.index(from: 1, movingRows: -1) == 0)
        var clicked: [Int] = []
        view.onActivate = { clicked.append($0) }
        view.press(.primary, at: view.center(ofTile: 3), time: 1)
        view.release(.primary, at: view.center(ofTile: 3))
        #expect(clicked == [3])
        view.select(1)
        #expect(view.selectionAnnouncement?.hasSuffix("Tab in Safari, 2 of 6") == true)
    }

    @Test func nothingOfASearchStays() {
        let view = content(5)
        let size = view.frame.size
        view.beginSearch(includesTabs: true, maximumHeight: 700)
        view.setSearchText("report")
        let results = WindowSearch.run("report", windows: [], tabs: SwitcherFixtures.tabs)
        view.show(results, selection: 0)
        view.endSearch()
        #expect(view.searchField.field.stringValue.isEmpty)
        view.show(items: SwitcherFixtures.windows(5), selection: 1, visibleSize: screen)
        #expect(view.frame.size == size && view.selectionAnnouncement?.contains("2 of 5") == true)
    }

    @Test func theNoteNamesBrowsers() {
        #expect(SearchNoteView.text(for: ["Safari"]) == "Tabs in Safari are not included.")
        #expect(SearchNoteView.text(for: ["Safari", "Google Chrome"]) == "Tabs in Safari and Google Chrome are not included.")
    }

    @Test func aMatchThatWouldBeCutOffIsBroughtIntoView() throws {
        let text = "Directions to the airport"
        let range = try #require(text.range(of: "airport")), font = NSFont.systemFont(ofSize: 12)
        #expect(Highlight.text(text, [range], font: font, width: 80).string == "…the airport")
        #expect(Highlight.text(text, [range], font: font, width: 400).string == text)
        let start = try #require(text.range(of: "Direct"))
        #expect(Highlight.text(text, [start], font: font, width: 80).string == text, "the end is cut off as usual")
    }

    @Test func matchesAreBold() throws {
        let text = "Quarterly report"
        let marked = Highlight.text(text, [try #require(text.range(of: "report"))], font: .systemFont(ofSize: 12))
        #expect(marked.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor == .secondaryLabelColor)
        #expect(marked.attribute(.foregroundColor, at: 10, effectiveRange: nil) as? NSColor == .labelColor)
    }
}

@MainActor @Suite struct SearchKeyboardTests {
    private let window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: true)

    private func key(_ code: CGKeyCode, _ flags: CGEventFlags, isRepeat: Bool = false) throws -> NSEvent {
        let event = try #require(CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: true))
        event.flags = flags
        event.setIntegerValueField(.keyboardEventAutorepeat, value: isRepeat ? 1 : 0)
        return try #require(NSEvent(cgEvent: event))
    }

    private func keyboard(held: Modifiers) -> SearchKeyboard {
        let keyboard = SearchKeyboard()
        keyboard.start(in: window, held: held)
        return keyboard
    }

    @Test(arguments: [(Modifiers.option, CGEventFlags.maskAlternate), (.command, .maskCommand), (.control, .maskControl)])
    func lettersArePlainWhileTheModifierIsStillHeld(modifier: Modifiers, flag: CGEventFlags) throws {
        let keyboard = keyboard(held: modifier)
        defer { keyboard.stop() }
        let plain = try key(5, [])
        let result = try #require(keyboard.handle(key(5, flag)))
        #expect(result.characters == plain.characters && result.modifierFlags.isDisjoint(with: [.option, .command, .control]))
    }

    @Test func onceLetGoTheModifierCountsAgain() throws {
        let keyboard = keyboard(held: .option)
        defer { keyboard.stop() }
        _ = keyboard.handle(try key(5, []))
        #expect(try #require(keyboard.handle(key(5, .maskAlternate))).modifierFlags.contains(.option))
    }

    @Test func theKeyThatStartedItDoesNotRepeatIntoTheField() throws {
        let keyboard = keyboard(held: .option)
        defer { keyboard.stop() }
        #expect(keyboard.handle(try key(1, .maskAlternate, isRepeat: true)) == nil)
        #expect(keyboard.handle(try key(5, .maskAlternate)) != nil)
        #expect(keyboard.handle(try key(5, .maskAlternate, isRepeat: true)) != nil, "a held letter or delete repeats")
    }

    @Test func commandShortcutsDoNotReachTheMenu() throws {
        let keyboard = keyboard(held: [])
        defer { keyboard.stop() }
        for code: CGKeyCode in [12, 13, 43, 0] { // Q W , A
            #expect(keyboard.handle(try key(code, .maskCommand)) == nil)
        }
        #expect(keyboard.handle(try key(51, .maskCommand)) != nil, "⌘⌫ edits")
        #expect(SearchKeyboard.commandLetter(of: try key(51, .maskCommand)) != "v")
    }
}
