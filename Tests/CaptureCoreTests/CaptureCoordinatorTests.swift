import CoreGraphics
import Foundation
import Testing
@testable import CaptureCore

private let display = DisplaySnapshot(id: 1, frame: CGRect(x: 0, y: 0, width: 100, height: 80), scale: 2)
private let window = ScreenWindow(id: 9, frame: CGRect(x: 10, y: 10, width: 50, height: 40))

private func image(_ width: Int, _ height: Int) -> CGImage {
    CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!.makeImage()!
}

@MainActor private final class Screen: ScreenReading {
    var displays = [display]
    var pointer = CGPoint(x: 5, y: 5)
    var fails = false, hangs = false
    var alone: CapturedPicture?
    var events: [String] = []
    func freeze(_ displays: [DisplaySnapshot]) async throws -> [FrozenDisplay] {
        events.append("freeze")
        if hangs { try await Task.sleep(for: .seconds(3600)) }
        if fails { throw CancellationError() }
        return displays.map { FrozenDisplay(display: $0, image: image(200, 160)) }
    }
    func windows() async -> [ScreenWindow]? { [window] }
    func picture(ofWindow id: UInt32) async -> CapturedPicture? { alone }
    var moved: [CGPoint] = []
    func movePointer(to point: CGPoint) { moved.append(point); pointer = point }
}

@MainActor private final class Overlay: CaptureOverlayPresenting {
    var isUp = false, shows = 0
    func cover(_ displays: [DisplaySnapshot]) { isUp = true }
    func show(_ pictures: [FrozenDisplay]) { shows += 1 }
    func setMode(_ mode: CaptureMachine.Mode) {}
    var highlights: [CaptureHighlight?] = [], focus: MagnifierFocus?
    func highlight(_ highlight: CaptureHighlight?) { highlights.append(highlight) }
    func magnify(_ focus: MagnifierFocus?) { self.focus = focus }
    func hide() { isUp = false }
}

@MainActor private final class Notices: CaptureNoticePresenting {
    var shown: [CaptureNotice] = [], isUp = false
    func show(_ notice: CaptureNotice, preview: CapturedPicture?, on display: DisplaySnapshot?) { shown.append(notice); isUp = true }
    func dismiss() -> Bool { defer { isUp = false }; return isUp }
}

/// Says what it was given instead of encoding it.
private struct Encoder: CaptureEncoding {
    func encode(_ picture: CapturedPicture, pixels: CGRect?) async -> EncodedCapture? {
        let size = pixels.map { "\(Int($0.minX)) \(Int($0.minY)) \(Int($0.width)) \(Int($0.height))" } ?? "all \(picture.image.width)"
        return EncodedCapture(png: Data(size.utf8), preview: picture)
    }
}

@MainActor private final class Clipboard: ClipboardWriting {
    var contents = ["before"]
    func write(png: Data) -> Bool { contents.append(String(decoding: png, as: UTF8.self)); return true }
}

private actor Store: CaptureStoring {
    var works = true
    var files: [String] = []
    func refuse() { works = false }
    func save(_ png: Data, at date: Date, in folder: String?) async -> Bool {
        if works { files.append(String(decoding: png, as: UTF8.self)) }
        return works
    }
    nonisolated func name(of folder: String?) -> String { folder ?? "Screenshots" }
}

@MainActor private final class Fixture {
    let screen = Screen(), overlay = Overlay(), notices = Notices(), clipboard = Clipboard(), store = Store()
    let coordinator: CaptureCoordinator
    init(patience: TimeInterval = 5) {
        var timing = CaptureCoordinator.Timing()
        timing.patience = patience
        timing.clearing = 0
        coordinator = CaptureCoordinator(
            screen: screen, overlay: overlay, notices: notices, encoder: Encoder(), clipboard: clipboard, store: store, timing: timing
        )
    }
    func wait(_ condition: () -> Bool) async { for _ in 0..<300 where !condition() { try? await Task.sleep(for: .milliseconds(5)) } }
    func choose() async {
        let before = overlay.shows
        coordinator.trigger(.area)
        await wait { overlay.shows > before }
    }
    func drag() {
        coordinator.pointerDown(at: CGPoint(x: 10, y: 10), display: 1)
        coordinator.pointerMoved(to: CGPoint(x: 20, y: 30))
        coordinator.pointerUp(at: CGPoint(x: 20, y: 30))
    }
}

@MainActor @Suite struct CaptureCoordinatorTests {
    @Test func anAreaIsCutInPixelsAndCopied() async {
        let f = Fixture()
        await f.choose()
        #expect(f.overlay.isUp && f.coordinator.isChoosing)
        f.drag()
        #expect(!f.overlay.isUp && f.notices.shown.isEmpty, "told only once it is true")
        await f.coordinator.settle()
        #expect(f.clipboard.contents == ["before", "20 20 20 40"] && f.notices.shown == [.copied])
        #expect(await f.store.files.isEmpty)
    }

    @Test func aWindowIsCapturedAloneOrCutWhenItIsGone() async {
        for isGone in [false, true] {
            let f = Fixture()
            f.screen.alone = isGone ? nil : CapturedPicture(image: image(77, 60), scale: 2)
            await f.choose()
            f.coordinator.space()
            f.coordinator.pointerDown(at: CGPoint(x: 20, y: 20), display: 1)
            f.coordinator.pointerUp(at: CGPoint(x: 20, y: 20))
            await f.coordinator.settle()
            #expect(f.clipboard.contents.last == (isGone ? "20 20 100 80" : "all 77"))
        }
    }

    @Test func theFullScreenCoversNothing() async {
        let f = Fixture()
        f.coordinator.trigger(.fullScreen)
        #expect(!f.overlay.isUp && !f.coordinator.isChoosing)
        await f.wait { !f.notices.shown.isEmpty }
        #expect(f.clipboard.contents.last == "all 200" && f.notices.shown == [.copied] && f.overlay.shows == 0)
    }

    @Test func cancellingLeavesEverythingAsItWas() async {
        let f = Fixture()
        f.coordinator.destination = .copyAndSave
        await f.choose()
        f.coordinator.back()
        await f.coordinator.settle()
        #expect(!f.overlay.isUp && f.clipboard.contents == ["before"] && f.notices.shown.isEmpty)
        #expect(await f.store.files.isEmpty)
    }

    @Test func onlySavedLeavesTheClipboardAlone() async {
        let f = Fixture()
        f.coordinator.destination = .save
        await f.choose()
        f.drag()
        await f.coordinator.settle()
        #expect(f.clipboard.contents == ["before"] && f.notices.shown == [.saved(folder: "Screenshots")])
        #expect(await f.store.files == ["20 20 20 40"])
    }

    @Test(arguments: [(CaptureDestination.save, CaptureNotice.copiedInstead(folder: "Screenshots")), (.copyAndSave, .copiedNotSaved(folder: "Screenshots"))])
    func whatCannotBeSavedIsCopied(destination: CaptureDestination, notice: CaptureNotice) async {
        let f = Fixture()
        await f.store.refuse()
        f.coordinator.destination = destination
        await f.choose()
        f.drag()
        await f.coordinator.settle()
        #expect(f.clipboard.contents == ["before", "20 20 20 40"] && f.notices.shown == [notice])
    }

    @Test func aFailedCaptureIsReportedAndLetsGoOfTheScreen() async {
        let f = Fixture()
        f.screen.fails = true
        f.coordinator.trigger(.area)
        #expect(f.overlay.isUp)
        await f.wait { !f.notices.shown.isEmpty }
        #expect(f.notices.shown == [.captureFailed] && !f.overlay.isUp && f.clipboard.contents == ["before"])
    }

    @Test func aPictureThatNeverComesDoesNotLockTheScreen() async {
        let f = Fixture(patience: 0.05)
        f.screen.hangs = true
        f.coordinator.trigger(.area)
        await f.wait { !f.notices.shown.isEmpty }
        #expect(f.notices.shown == [.captureFailed] && !f.overlay.isUp && !f.coordinator.isChoosing)
    }

    @Test func theNextCaptureTakesTheConfirmationAwayFirst() async {
        let f = Fixture()
        f.coordinator.trigger(.fullScreen)
        await f.wait { f.notices.isUp }
        f.coordinator.trigger(.area)
        #expect(!f.notices.isUp)
        await f.wait { f.overlay.shows == 1 }
        #expect(!f.notices.isUp && f.screen.events.count == 2)
    }

    @Test func interruptedWhileFreezingNothingAppearsLater() async {
        let f = Fixture()
        f.coordinator.trigger(.area)
        f.coordinator.interrupt()
        #expect(!f.overlay.isUp)
        try? await Task.sleep(for: .milliseconds(50))
        #expect(f.overlay.shows == 0 && f.notices.shown.isEmpty)
    }

    @Test func theAreaCapturedIsKeptAndCapturedAgain() async {
        let f = Fixture()
        var kept: [PreviousArea] = []
        f.coordinator.onAreaCaptured = { kept.append($0) }
        await f.choose()
        f.drag()
        await f.coordinator.settle()
        #expect(kept == [PreviousArea(display: 1, rect: CGRect(x: 10, y: 10, width: 10, height: 20))])
        #expect(f.coordinator.previousArea == kept.first)
        f.coordinator.trigger(.previousArea)
        #expect(!f.overlay.isUp, "no overlay")
        await f.wait { f.notices.shown.count == 2 }
        #expect(f.clipboard.contents.suffix(2) == ["20 20 20 40", "20 20 20 40"])
    }

    @Test func aPreviousAreaWithoutItsDisplayIsReported() async {
        let f = Fixture()
        f.coordinator.previousArea = PreviousArea(display: 9, rect: CGRect(x: 50, y: 50, width: 500, height: 50))
        f.coordinator.trigger(.previousArea)
        #expect(f.notices.shown == [.previousAreaGone] && f.clipboard.contents == ["before"])
    }

    @Test func keysMoveThePointerAndTheMagnifierFollows() async {
        let f = Fixture()
        f.coordinator.showsMagnifier = true
        await f.choose()
        #expect(f.overlay.focus == MagnifierFocus(point: CGPoint(x: 5, y: 5), display: 1))
        f.coordinator.arrow(ArrowKey(dx: 1, dy: 0))
        // From pixel 10 to 11 of a display at 2×, in its middle.
        #expect(f.screen.moved == [CGPoint(x: 5.75, y: 5.25)] && f.overlay.focus?.point == CGPoint(x: 5.75, y: 5.25))
        f.coordinator.confirm()
        f.coordinator.arrow(ArrowKey(dx: 10, dy: 10, large: true))
        f.coordinator.confirm()
        await f.coordinator.settle()
        #expect(f.clipboard.contents.last == "11 10 101 101", "both corner pixels are in it")
    }

    @Test func adjustingWaitsForReturn() async {
        let f = Fixture()
        f.coordinator.adjustsBeforeCapturing = true
        await f.choose()
        f.drag()
        #expect(f.overlay.isUp && f.coordinator.isChoosing)
        f.coordinator.arrow(ArrowKey(dx: 0, dy: 1, edge: true))
        f.coordinator.confirm()
        await f.coordinator.settle()
        #expect(f.clipboard.contents.last == "20 20 20 41")
    }
}
