import AppKit
import SwitcherCore
import Testing
@testable import SwitcherUI

@MainActor private final class Fixture {
    let view = SwitcherContentView(backgroundStyle: .opaque, icon: { _ in nil })
    var log: [String] = []
    private var windows: [WindowSnapshot]

    init(count: Int = 4) {
        windows = (1...count).map { WindowSnapshot(id: WindowID(UInt32($0)), pid: Int32($0), appName: "App", title: "W\($0)") }
        view.onAction = { [weak self] action, index in self?.log.append("\(action) \(index)") }
        view.onActivate = { [weak self] index in self?.log.append("activate \(index)") }
        show()
    }

    func show() { view.show(items: windows, selection: 0, visibleSize: CGSize(width: 1400, height: 800)) }

    /// A tile goes, as the panel does it.
    func remove(_ index: Int, at time: TimeInterval) {
        windows.remove(at: index)
        show()
        view.ignoreClicks(until: time + 0.5)
    }

    /// The middle of a window control on a tile, going by its place in the tile's corner.
    func control(_ action: WindowAction, onTile index: Int) -> NSPoint? {
        // Outside a window nothing asks for layout by itself.
        view.layoutSubtreeIfNeeded()
        let center = view.center(ofTile: index)
        for dy in stride(from: CGFloat(-90), through: 90, by: 3) {
            for dx in stride(from: CGFloat(-120), through: 120, by: 3) {
                let point = NSPoint(x: center.x + dx, y: center.y + dy)
                if view.control(at: point) == action { return point }
            }
        }
        return nil
    }

    func click(_ button: SwitcherContentView.PointerButton, at point: NSPoint, time: TimeInterval = 10) {
        view.press(button, at: point, time: time)
        view.release(button, at: point)
    }
}

@MainActor @Suite struct PointerTests {
    @Test func clickingATileSwitchesAndMiddleClickCloses() {
        let f = Fixture()
        f.click(.primary, at: f.view.center(ofTile: 2))
        f.click(.middle, at: f.view.center(ofTile: 1))
        #expect(f.log == ["activate 2", "close 1"])
    }

    @Test func everyButtonDoesItsActionAndDoesNotSwitch() throws {
        let f = Fixture()
        f.view.showControls(on: 1)
        for action in [WindowAction.close, .minimize, .fullscreen] {
            f.click(.primary, at: try #require(f.control(action, onTile: 1)))
        }
        #expect(f.log == ["close 1", "minimize 1", "fullscreen 1"])
        #expect(f.control(.close, onTile: 2) == nil, "only one tile has buttons")
    }

    @Test func releasingElsewhereTakesTheClickBack() throws {
        let f = Fixture()
        for button in [SwitcherContentView.PointerButton.primary, .middle] {
            f.view.press(button, at: f.view.center(ofTile: 0), time: 10)
            f.view.release(button, at: f.view.center(ofTile: 1))
        }
        f.view.showControls(on: 1)
        f.view.press(.primary, at: try #require(f.control(.close, onTile: 1)), time: 10)
        f.view.release(.primary, at: f.view.center(ofTile: 1))
        #expect(f.log.isEmpty)
    }

    @Test func aDoubleMiddleClickClosesOneWindow() {
        let f = Fixture()
        let point = f.view.center(ofTile: 1)
        f.click(.middle, at: point, time: 10)
        f.remove(1, at: 10.1)
        f.click(.middle, at: point, time: 10.3)
        #expect(f.log == ["close 1"])
        f.click(.middle, at: f.view.center(ofTile: 1), time: 10.7)
        #expect(f.log == ["close 1", "close 1"], "a later click counts again")
    }

    @Test func aDoubleClickOnACloseButtonNeitherClosesNorSwitchesTwice() throws {
        let f = Fixture()
        f.view.showControls(on: 1)
        let point = try #require(f.control(.close, onTile: 1))
        f.click(.primary, at: point, time: 10)
        f.remove(1, at: 10.1)
        f.click(.primary, at: point, time: 10.3)
        #expect(f.log == ["close 1"])
    }

    @Test func aTileGoingWhileAButtonIsDownCancelsTheClick() {
        let f = Fixture()
        let point = f.view.center(ofTile: 1)
        f.view.press(.middle, at: point, time: 10)
        f.remove(1, at: 10.05)
        f.view.release(.middle, at: point)
        #expect(f.log.isEmpty)
    }
}

@MainActor @Suite struct DragTests {
    @MainActor private final class Dragging {
        let view = SwitcherContentView(backgroundStyle: .opaque, icon: { _ in nil })
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 400), styleMask: .borderless, backing: .buffered, defer: true)
        var selected: [Int] = [], dropped: [String] = [], asked = 0
        var answer: (@MainActor (Set<Int32>) -> Void)?
        let file = URL(fileURLWithPath: "/tmp/a.png")

        init() {
            let windows = (1...2).map { WindowSnapshot(id: WindowID(UInt32($0)), pid: Int32($0), appName: "App", title: "W\($0)") }
            window.contentView = view
            view.show(items: windows + [WindowSnapshot(app: AppFacts(pid: 3, name: "Notes"))], selection: 0, visibleSize: CGSize(width: 1400, height: 800))
            view.onPointerMoved = { [weak self] index, _ in
                self?.selected.append(index)
                return true
            }
            view.onFiles = { [weak self] _, answer in
                self?.asked += 1
                self?.answer = answer
            }
            view.onDrop = { [weak self] files, index in
                self?.dropped.append("\(files.map(\.lastPathComponent)) \(index)")
                return true
            }
        }
    }

    @Test func onlyThePanelAndTheSearchFieldTakePartInDrags() {
        #expect(!NSImageView().registeredDraggedTypes.isEmpty, "what this is about")
        let d = Dragging()
        _ = d.view.beginSearch(includesTabs: true, maximumHeight: 800)
        _ = d.view.show(WindowSearch.run("a", windows: SwitcherFixtures.windows(4), tabs: SwitcherFixtures.tabs), selection: 0)
        var taking: [String] = []
        func visit(_ view: NSView) {
            if view === d.view.searchField.field { return }
            if view !== d.view, !view.registeredDraggedTypes.isEmpty { taking.append("\(type(of: view))") }
            view.subviews.forEach(visit)
        }
        visit(d.view)
        #expect(taking.isEmpty)
        #expect(!d.view.registeredDraggedTypes.isEmpty)
    }

    @Test func pointingSelectsWhateverIsDragged() {
        let d = Dragging()
        d.view.dragBegan([])
        #expect(d.view.drag(to: d.view.center(ofTile: 1), allowed: .copy) == [])
        #expect(d.selected == [1] && d.asked == 0)
        #expect(!d.view.drop(at: d.view.center(ofTile: 1)) && d.dropped.isEmpty)
    }

    @Test func filesCanOnlyBeDroppedWhereTheyOpen() {
        let d = Dragging()
        d.view.dragBegan([d.file])
        #expect(d.view.drag(to: d.view.center(ofTile: 1), allowed: .every) == [], "not known yet")
        d.answer?([2, 3])
        #expect(d.view.drag(to: d.view.center(ofTile: 1), allowed: .every) == .copy)
        #expect(d.view.drag(to: d.view.center(ofTile: 0), allowed: .every) == [])
        #expect(d.view.drag(to: NSPoint(x: 1, y: 1), allowed: .every) == [])
        #expect(!d.view.drop(at: d.view.center(ofTile: 0)) && d.view.drop(at: d.view.center(ofTile: 2)))
        #expect(d.dropped == ["[\"a.png\"] 2"])
    }

    @Test func anAnswerAboutAnEarlierDragIsNotUsed() {
        let d = Dragging()
        d.view.dragBegan([d.file])
        let late = d.answer
        d.view.dragEnded()
        d.view.dragBegan([d.file])
        late?([1, 2])
        #expect(d.view.drag(to: d.view.center(ofTile: 1), allowed: .every) == [])
    }

    @Test func anyModifierOfTheSwitcherAllowsDroppingButNeverAMove() {
        let d = Dragging()
        d.view.dragBegan([d.file])
        d.answer?([2])
        let point = d.view.center(ofTile: 1)
        #expect(d.view.drag(to: point, allowed: .link) == .link, "⌃ held")
        #expect(d.view.drag(to: point, allowed: .generic) == .generic, "⌘ held")
        #expect(d.view.drag(to: point, allowed: .move) == [])
    }

    @Test func aDropJustAfterTilesMovedIsIgnored() {
        let d = Dragging()
        d.view.dragBegan([d.file])
        d.answer?([2])
        d.view.ignoreClicks(until: 20)
        let point = d.view.center(ofTile: 1)
        #expect(d.view.drag(to: point, allowed: .copy, time: 19) == [] && !d.view.drop(at: point, time: 19))
        #expect(d.view.drop(at: point, time: 21))
    }
}
