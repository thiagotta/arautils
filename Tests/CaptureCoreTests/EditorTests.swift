import CoreGraphics
import Testing
@testable import CaptureCore

private func editor(_ width: CGFloat = 400, _ height: CGFloat = 300) -> Editor {
    // Text is 10 points a character, as high as its font.
    Editor(size: CGSize(width: width, height: height), measure: { CGSize(width: CGFloat($0.count) * 10, height: $1) }, fill: { _ in EditorRGBA(1, 1, 1) })
}

private extension Editor {
    mutating func drag(_ from: CGPoint, _ to: CGPoint, constrained: Bool = false) {
        pointerDown(at: from)
        pointerDragged(to: CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2), constrained: constrained)
        pointerUp(at: to, constrained: constrained)
    }
}

@Suite struct EditorTests {
    @Test func opensWithTheArrowInRedAndNothingToUndo() {
        let e = editor()
        #expect(e.tool == .pen && e.color == .red && e.size == .medium && !e.canUndo && e.isUnchanged)
        #expect(e.document.crop == CGRect(x: 0, y: 0, width: 400, height: 300))
    }

    @Test func anArrowFollowsTheDragAndIsSelected() {
        var e = editor()
        e.choose(.arrow)
        e.pointerDown(at: CGPoint(x: 10, y: 10))
        e.pointerDragged(to: CGPoint(x: 50, y: 40))
        #expect(e.draft == .mark(.arrow(from: CGPoint(x: 10, y: 10), to: CGPoint(x: 50, y: 40), color: .red, size: .medium)))
        e.pointerUp(at: CGPoint(x: 100, y: 80))
        #expect(e.document.marks.map(\.kind) == [.arrow(from: CGPoint(x: 10, y: 10), to: CGPoint(x: 100, y: 80), color: .red, size: .medium)])
        #expect(e.selection == e.document.marks.first?.id && e.draft == nil && !e.isUnchanged)
    }

    @Test func shiftKeepsArrowsTo45DegreesAndBoxesSquare() {
        var e = editor()
        e.choose(.arrow)
        e.drag(CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 90), constrained: true)
        e.choose(.box)
        e.drag(CGPoint(x: 200, y: 200), CGPoint(x: 150, y: 230), constrained: true)
        #expect(e.document.marks.map(\.kind) == [
            .arrow(from: .zero, to: CGPoint(x: 95, y: 95), color: .red, size: .medium),
            .box(CGRect(x: 150, y: 200, width: 50, height: 50), color: .red, size: .medium),
        ])
    }

    @Test func shortDragsAddNothing() {
        var e = editor()
        e.drag(CGPoint(x: 10, y: 10), CGPoint(x: 12, y: 12))
        e.choose(.crop)
        e.drag(CGPoint(x: 10, y: 10), CGPoint(x: 100, y: 12))
        #expect(e.document.marks.isEmpty && !e.canUndo && e.isUnchanged)
    }

    @Test func escapeDropsTheDraftThenTheSelection() {
        var e = editor()
        e.choose(.arrow)
        e.drag(CGPoint(x: 10, y: 10), CGPoint(x: 100, y: 100))
        e.pointerDown(at: CGPoint(x: 200, y: 200))
        e.pointerDragged(to: CGPoint(x: 250, y: 250))
        #expect(e.cancel() && e.draft == nil)
        e.pointerUp(at: CGPoint(x: 250, y: 250))
        #expect(e.document.marks.count == 1, "the dropped arrow is not added when the pointer goes up")
        #expect(e.cancel() == false || e.selection == nil)
        #expect(e.cancel() == false, "nothing left: the window closes")
    }

    @Test func aCoverTakesTheColourAroundIt() {
        var e = Editor(size: CGSize(width: 100, height: 100), measure: { _, _ in .zero }, fill: { EditorRGBA($0.width / 100, 0, 0) })
        e.choose(.cover)
        e.drag(CGPoint(x: 10, y: 10), CGPoint(x: 60, y: 30))
        #expect(e.document.marks.map(\.kind) == [.cover(CGRect(x: 10, y: 10, width: 50, height: 20), fill: EditorRGBA(0.5, 0, 0))])
    }

    @Test func textIsAddedWhenTypedAndNotWhenEmpty() {
        var e = editor()
        e.choose(.text)
        e.pointerDown(at: CGPoint(x: 20, y: 30))
        #expect(e.typing == Editor.TextRequest(at: CGPoint(x: 20, y: 30), text: "", color: .red, size: .medium, editing: nil))
        e.finishTyping("Click here")
        e.pointerDown(at: CGPoint(x: 20, y: 100))
        e.finishTyping("   ")
        #expect(e.document.marks.map(\.kind) == [.text("Click here", at: CGPoint(x: 20, y: 30), color: .red, size: .medium)] && e.typing == nil)
    }

    @Test func doubleClickingATextEditsIt() {
        var e = editor()
        e.choose(.text)
        e.pointerDown(at: CGPoint(x: 20, y: 30))
        e.finishTyping("Old")
        e.choose(.select)
        e.pointerDown(at: CGPoint(x: 25, y: 40), clickCount: 2)
        #expect(e.typing?.text == "Old" && e.typing?.editing != nil)
        e.finishTyping("New")
        #expect(e.document.marks.map(\.kind) == [.text("New", at: CGPoint(x: 20, y: 30), color: .red, size: .medium)])
        e.undo()
        #expect(e.document.marks.map(\.kind) == [.text("Old", at: CGPoint(x: 20, y: 30), color: .red, size: .medium)])
    }

    @Test func cropKeepsOnlyTheAreaAndCropsWithinTheCrop() {
        var e = editor()
        e.choose(.crop)
        e.drag(CGPoint(x: 50, y: 40), CGPoint(x: 250, y: 200))
        #expect(e.document.crop == CGRect(x: 50, y: 40, width: 200, height: 160))
        e.drag(CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 100))
        #expect(e.document.crop == CGRect(x: 50, y: 40, width: 50, height: 60), "never beyond the earlier crop")
    }

    @Test func selectMovesTheTopmostMark() {
        var e = editor()
        e.choose(.box)
        e.drag(CGPoint(x: 10, y: 10), CGPoint(x: 110, y: 110))
        e.choose(.cover)
        e.drag(CGPoint(x: 100, y: 100), CGPoint(x: 150, y: 150))
        e.choose(.select)
        e.drag(CGPoint(x: 130, y: 130), CGPoint(x: 150, y: 140))
        #expect(e.document.marks.map(\.kind).last == .cover(CGRect(x: 120, y: 110, width: 50, height: 50), fill: EditorRGBA(1, 1, 1)))
        e.undo()
        #expect(e.document.marks.map(\.kind).last == .cover(CGRect(x: 100, y: 100, width: 50, height: 50), fill: EditorRGBA(1, 1, 1)))
        e.pointerDown(at: CGPoint(x: 60, y: 60))
        #expect(e.selection == nil, "the inside of a box is not the box")
        e.pointerDown(at: CGPoint(x: 10, y: 60))
        #expect(e.selection == e.document.marks.first?.id)
    }

    @Test func colourAndSizeApplyToTheSelectionAndUndo() {
        var e = editor()
        e.choose(.box)
        e.drag(CGPoint(x: 10, y: 10), CGPoint(x: 110, y: 110))
        e.choose(EditorColor.yellow)
        e.choose(EditorSize.thick)
        #expect(e.document.marks.first?.kind == .box(CGRect(x: 10, y: 10, width: 100, height: 100), color: .yellow, size: .thick))
        e.undo()
        e.undo()
        #expect(e.document.marks.first?.kind == .box(CGRect(x: 10, y: 10, width: 100, height: 100), color: .red, size: .medium))
    }

    @Test func deleteUndoAndRedo() {
        var e = editor()
        e.choose(.crop)
        e.drag(CGPoint(x: 0, y: 0), CGPoint(x: 200, y: 200))
        e.choose(.arrow)
        e.drag(CGPoint(x: 10, y: 10), CGPoint(x: 100, y: 100))
        e.drag(CGPoint(x: 10, y: 150), CGPoint(x: 100, y: 150))
        e.deleteSelection()
        #expect(e.document.marks.count == 1 && e.selection == nil)
        for _ in 0..<4 { e.undo() }
        #expect(e.isUnchanged && !e.canUndo)
        e.redo()
        #expect(e.document.crop.width == 200 && e.canRedo)
        e.drag(CGPoint(x: 10, y: 10), CGPoint(x: 100, y: 100))
        #expect(!e.canRedo, "a new step drops what could be redone")
    }

    @Test func deliveredIsUnchanged() {
        var e = editor()
        e.drag(CGPoint(x: 10, y: 10), CGPoint(x: 100, y: 100))
        e.delivered(e.document)
        #expect(e.isUnchanged)
        e.undo()
        #expect(!e.isUnchanged)
    }

    @Test func theMostCommonColourOnTheEdgeWins() {
        let white = (UInt8(255), UInt8(255), UInt8(255)), nearlyWhite = (UInt8(250), UInt8(252), UInt8(255)), black = (UInt8(0), UInt8(0), UInt8(0))
        let colour = CoverColor.mostCommon([white, nearlyWhite, white, black, black])
        #expect(colour.red > 0.98 && colour.blue == 1)
        #expect(CoverColor.mostCommon([white, black]) == EditorRGBA(1, 1, 1), "a tie goes to the lighter")
        #expect(CoverColor.mostCommon([]) == EditorRGBA(0.5, 0.5, 0.5))
    }

    @Test func thePenFollowsThePointerAndShiftMakesItStraight() {
        var e = editor()
        e.pointerDown(at: CGPoint(x: 10, y: 10))
        for x in stride(from: 12, through: 60, by: 2) { e.pointerDragged(to: CGPoint(x: CGFloat(x), y: 10 + CGFloat(x % 7))) }
        e.pointerDragged(to: CGPoint(x: 60.2, y: 14))
        e.pointerUp(at: CGPoint(x: 60.2, y: 14))
        guard case .pen(let points, .red, .medium)? = e.document.marks.first?.kind else { Issue.record("no pen line"); return }
        #expect(points.first == CGPoint(x: 10, y: 10) && points.count == 26, "points closer than half a point are dropped")
        #expect(e.selection == e.document.marks.first?.id && e.hit(CGPoint(x: 30, y: 13)) != nil && e.hit(CGPoint(x: 30, y: 40)) == nil)
        e.pointerDown(at: CGPoint(x: 10, y: 100))
        e.pointerDragged(to: CGPoint(x: 50, y: 103), constrained: true)
        e.pointerUp(at: CGPoint(x: 90, y: 102), constrained: true)
        #expect(e.document.marks.last?.kind == .pen([CGPoint(x: 10, y: 100), CGPoint(x: 90, y: 102)], color: .red, size: .medium))
        e.pointerDown(at: CGPoint(x: 200, y: 200))
        e.pointerUp(at: CGPoint(x: 201, y: 201))
        #expect(e.document.marks.count == 2, "a dot is not a line")
    }

    @Test func marksPastTheEdgeGrowTheFrameUpToTheLimit() {
        var e = editor()
        let full = e.document.crop
        e.limit = full.insetBy(dx: -40, dy: -40)
        e.pointerDown(at: CGPoint(x: 20, y: full.maxY - 10))
        e.pointerDragged(to: CGPoint(x: 120, y: full.maxY + 12))
        e.pointerUp(at: CGPoint(x: 200, y: full.maxY + 500))
        guard case .pen(let points, _, _)? = e.document.marks.last?.kind else { Issue.record("no pen line"); return }
        #expect(points.last == CGPoint(x: 200, y: full.maxY + 40), "held at the limit")
        #expect(e.document.crop.minY == full.minY && e.document.crop.maxY == full.maxY + 40 && e.document.crop.width == full.width)
        e.undo()
        #expect(e.document.crop == full && e.document.marks.isEmpty, "the room goes with the mark")
        e.redo()
        #expect(e.document.crop.maxY == full.maxY + 40, "no further than the limit")
    }

    @Test func coversStayOnTheCaptureAndMovesGrowTheFrame() {
        var e = editor()
        let full = e.document.crop
        e.choose(.cover)
        e.pointerDown(at: CGPoint(x: full.maxX - 20, y: 10))
        e.pointerUp(at: CGPoint(x: full.maxX + 30, y: 40))
        #expect(e.document.crop == full)
        guard case .cover(let rect, _)? = e.document.marks.last?.kind else { Issue.record("no cover"); return }
        #expect(rect.maxX == full.maxX && rect.width == 20)
        e.choose(.box)
        e.pointerDown(at: CGPoint(x: 10, y: 60))
        e.pointerUp(at: CGPoint(x: 50, y: 100))
        e.choose(.select)
        e.pointerDown(at: CGPoint(x: 10, y: 80))
        e.pointerUp(at: CGPoint(x: -30, y: 80))
        #expect(e.document.crop.minX == -32 && e.document.crop.maxX == full.maxX)
        e.choose(.crop)
        e.pointerDown(at: CGPoint(x: -100, y: 50))
        e.pointerUp(at: CGPoint(x: 60, y: 110))
        #expect(e.document.crop == CGRect(x: -32, y: 50, width: 92, height: 60), "a crop keeps to the grown frame")
    }

    @Test func theHighlighterFollowsThePointerAndShiftMakesItStraight() {
        var e = editor()
        e.choose(.highlighter)
        e.pointerDown(at: CGPoint(x: 10, y: 10))
        e.pointerDragged(to: CGPoint(x: 30, y: 12))
        e.pointerUp(at: CGPoint(x: 60, y: 10))
        guard case .highlighter(let points, .red, .medium)? = e.document.marks.last?.kind else { Issue.record("no highlighter"); return }
        #expect(points.count == 3)
        e.drag(CGPoint(x: 10, y: 100), CGPoint(x: 90, y: 104), constrained: true)
        #expect(e.document.marks.last?.kind == .highlighter([CGPoint(x: 10, y: 100), CGPoint(x: 90, y: 104)], color: .red, size: .medium))
        // A click adds nothing.
        e.drag(CGPoint(x: 200, y: 200), CGPoint(x: 201, y: 200))
        #expect(e.document.marks.count == 2)
        // Its wide band is what selects it.
        e.choose(.select)
        e.pointerDown(at: CGPoint(x: 50, y: 108))
        #expect(e.selection == e.document.marks.last?.id)
    }

    @Test func ovalsFillTheDragAndShiftMakesCircles() {
        var e = editor()
        e.choose(.oval)
        e.drag(CGPoint(x: 10, y: 10), CGPoint(x: 110, y: 60))
        #expect(e.document.marks.last?.kind == .oval(CGRect(x: 10, y: 10, width: 100, height: 50), color: .red, size: .medium))
        e.drag(CGPoint(x: 200, y: 100), CGPoint(x: 260, y: 130), constrained: true)
        #expect(e.document.marks.last?.kind == .oval(CGRect(x: 200, y: 100, width: 60, height: 60), color: .red, size: .medium))
        // Picked on its outline, not in its middle.
        e.choose(.select)
        e.pointerDown(at: CGPoint(x: 60, y: 35))
        #expect(e.selection == nil)
        e.pointerDown(at: CGPoint(x: 60, y: 10))
        #expect(e.selection == e.document.marks.first?.id)
    }

    @Test func stepsNumberThemselvesAndKeepTheirNumbers() {
        var e = editor()
        e.choose(.step)
        for x in [20, 60, 100] {
            e.pointerDown(at: CGPoint(x: x, y: 20))
            e.pointerUp(at: CGPoint(x: x, y: 20))
        }
        #expect(e.document.marks.map(\.kind) == [20, 60, 100].enumerated().map { .step($0 + 1, at: CGPoint(x: $1, y: 20), color: .red, size: .medium) })
        // Deleting 2 leaves 1 and 3; the next is 4.
        e.choose(.select)
        e.pointerDown(at: CGPoint(x: 60, y: 20))
        e.pointerUp(at: CGPoint(x: 60, y: 20))
        e.deleteSelection()
        e.choose(.step)
        e.pointerDown(at: CGPoint(x: 140, y: 20))
        // Held: the disc shows where it goes.
        e.pointerDragged(to: CGPoint(x: 150, y: 30))
        #expect(e.draft == .mark(.step(4, at: CGPoint(x: 150, y: 30), color: .red, size: .medium)))
        e.pointerUp(at: CGPoint(x: 150, y: 30))
        #expect(e.document.marks.compactMap { if case .step(let n, _, _, _) = $0.kind { n } else { nil } } == [1, 3, 4])
        // Restyled, it keeps its number.
        e.choose(.yellow)
        #expect(e.document.marks.last?.kind == .step(4, at: CGPoint(x: 150, y: 30), color: .yellow, size: .medium))
    }

    @Test func spotlightsAndPixelatedAreasStayOnTheCapture() {
        var e = editor(400, 300)
        e.limit = CGRect(x: -40, y: -40, width: 480, height: 380)
        e.choose(.spotlight)
        e.drag(CGPoint(x: 300, y: 200), CGPoint(x: 430, y: 330))
        #expect(e.document.marks.last?.kind == .spotlight(CGRect(x: 300, y: 200, width: 100, height: 100)))
        e.choose(.pixelate)
        e.drag(CGPoint(x: -30, y: -30), CGPoint(x: 50, y: 40))
        #expect(e.document.marks.last?.kind == .pixelate(CGRect(x: 0, y: 0, width: 50, height: 40)))
        #expect(e.document.crop == CGRect(x: 0, y: 0, width: 400, height: 300))
        // Wholly outside: nothing.
        e.drag(CGPoint(x: -30, y: 100), CGPoint(x: -5, y: 150))
        #expect(e.document.marks.count == 2)
    }

    @Test func marksOverLargeAreasArePickedFirst() {
        var e = editor()
        e.choose(.arrow)
        e.drag(CGPoint(x: 50, y: 50), CGPoint(x: 150, y: 50))
        let arrow = e.document.marks.last?.id
        e.choose(.spotlight)
        e.drag(CGPoint(x: 20, y: 20), CGPoint(x: 200, y: 100))
        let spotlight = e.document.marks.last?.id
        e.choose(.select)
        e.pointerDown(at: CGPoint(x: 100, y: 50))
        e.pointerUp(at: CGPoint(x: 100, y: 50))
        #expect(e.selection == arrow)
        e.pointerDown(at: CGPoint(x: 100, y: 90))
        e.pointerUp(at: CGPoint(x: 100, y: 90))
        #expect(e.selection == spotlight)
    }

    @Test func everyToolHasItsOwnKey() {
        let keys = EditorTool.allCases.map(\.key)
        #expect(Set(keys).count == keys.count)
        #expect(EditorTool.highlighter.key == "h" && EditorTool.oval.key == "o" && EditorTool.step.key == "n" && EditorTool.spotlight.key == "s" && EditorTool.pixelate.key == "x")
    }
}
