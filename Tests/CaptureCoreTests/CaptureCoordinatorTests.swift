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
    var thumbnail: Thumbnail?
    func show(_ notice: CaptureNotice, preview: CapturedPicture?, on display: DisplaySnapshot?, thumbnail: Thumbnail?) {
        shown.append(notice)
        self.thumbnail = thumbnail
        isUp = true
    }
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
    var works = true
    /// One change per entry.
    func write(png: Data) -> Int? {
        guard works else { return nil }
        contents.append(String(decoding: png, as: UTF8.self))
        return contents.count
    }
    var text: [String] = []
    func write(text: String) -> Int? {
        guard works else { return nil }
        self.text.append(text)
        contents.append("text")
        return contents.count
    }
    func clear(ifUnchangedSince change: Int) -> Bool {
        guard contents.count == change else { return false }
        contents.append("")
        return true
    }
}

@MainActor private final class Finder: Sendable {
    nonisolated(unsafe) var revealed: [String] = []
}

private actor Store: CaptureStoring {
    var works = true
    var files: [String] = []
    var trashed: [String] = []
    func refuse() { works = false }
    func forget() { files = [] }
    func save(_ png: Data, at date: Date, in folder: String?) async -> String? {
        guard works else { return nil }
        files.append(String(decoding: png, as: UTF8.self))
        return "/\(folder ?? "Screenshots")/\(files.count)"
    }
    nonisolated func name(of folder: String?) -> String { folder ?? "Screenshots" }
    func trash(_ path: String) async -> Bool {
        guard files.indices.contains((Int(path.split(separator: "/").last ?? "") ?? 0) - 1) else { return false }
        trashed.append(path)
        return true
    }
    nonisolated let finder = Finder()
    @MainActor func reveal(_ path: String) { finder.revealed.append(path) }
}

@MainActor private final class Pins: CapturePinning, CaptureEditing {
    var pinned: [PinRequest] = []
    var edited: [PinRequest] = []
    func pin(_ request: PinRequest) { pinned.append(request) }
    func edit(_ request: PinRequest) { edited.append(request) }
}

/// Answers with what it was told, after the given delay.
private final class Reader: CaptureReading, @unchecked Sendable {
    var answer: ReadText? = ReadText(lines: ["Hello", "World"])
    var delay: Duration = .zero
    var asked: [String] = []
    func read(_ picture: CapturedPicture, pixels: CGRect?) async -> ReadText? {
        asked.append(pixels.map { "\(Int($0.minX)) \(Int($0.minY)) \(Int($0.width)) \(Int($0.height))" } ?? "all \(picture.image.width)")
        try? await Task.sleep(for: delay)
        return answer
    }
}

@MainActor private final class Fixture {
    let screen = Screen(), overlay = Overlay(), notices = Notices(), clipboard = Clipboard(), store = Store(), reader = Reader(), pins = Pins()
    let coordinator: CaptureCoordinator
    init(patience: TimeInterval = 5, reading: TimeInterval = 3) {
        var timing = CaptureCoordinator.Timing()
        timing.patience = patience
        timing.reading = reading
        timing.clearing = 0
        coordinator = CaptureCoordinator(
            screen: screen, overlay: overlay, notices: notices, encoder: Encoder(), clipboard: clipboard, store: store, reader: reader, timing: timing
        )
        coordinator.pins = pins
        coordinator.editor = pins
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

    // MARK: The picture in the corner

    @Test func thePictureOffersWhatHasNotHappened() {
        #expect(ThumbnailAction.available(copied: true, saved: false) == [.save, .pin, .delete, .close])
        #expect(ThumbnailAction.available(copied: false, saved: true) == [.copy, .showInFinder, .pin, .delete, .close])
        #expect(ThumbnailAction.available(copied: true, saved: true) == [.showInFinder, .pin, .delete, .close])
    }

    @Test func aCopiedCaptureCanBeSavedFromTheCorner() async {
        let f = Fixture()
        await f.choose()
        f.drag()
        await f.coordinator.settle()
        #expect(f.notices.thumbnail?.actions == [.save, .pin, .delete, .close])
        #expect(f.notices.thumbnail?.png == Data("20 20 20 40".utf8) && f.notices.thumbnail?.path == nil)
        #expect(f.notices.thumbnail?.fileName.hasPrefix("Screenshot ") == true)
        f.coordinator.act(.save)
        await f.coordinator.settle()
        #expect(await f.store.files == ["20 20 20 40"])
        #expect(f.notices.shown.last == .copiedAndSaved(folder: "Screenshots") && f.notices.isUp)
        #expect(f.notices.thumbnail?.actions == [.showInFinder, .pin, .delete, .close] && f.notices.thumbnail?.path == "/Screenshots/1")
        f.coordinator.act(.showInFinder)
        #expect(f.store.finder.revealed == ["/Screenshots/1"] && !f.notices.isUp)
        f.coordinator.act(.delete)
        await f.coordinator.settle()
        #expect(await f.store.trashed.isEmpty, "nothing is left to act on once the picture went")
    }

    @Test func aSavedCaptureCanBeCopiedFromTheCorner() async {
        let f = Fixture()
        f.coordinator.destination = .save
        await f.choose()
        f.drag()
        await f.coordinator.settle()
        #expect(f.clipboard.contents == ["before"] && f.notices.thumbnail?.actions == [.copy, .showInFinder, .pin, .delete, .close])
        f.coordinator.act(.copy)
        #expect(f.clipboard.contents.last == "20 20 20 40" && f.notices.shown.last == .copiedAndSaved(folder: "Screenshots"))
        #expect(f.notices.thumbnail?.actions == [.showInFinder, .pin, .delete, .close])
    }

    @Test func deleteTrashesTheFileAndEmptiesTheClipboard() async {
        let f = Fixture()
        f.coordinator.destination = .copyAndSave
        await f.choose()
        f.drag()
        await f.coordinator.settle()
        f.coordinator.act(.delete)
        await f.coordinator.settle()
        #expect(await f.store.trashed == ["/Screenshots/1"] && f.clipboard.contents.last == "" && !f.notices.isUp)
        #expect(f.notices.shown == [.copiedAndSaved(folder: "Screenshots")])
    }

    @Test func deleteLeavesWhatWasCopiedSince() async {
        let f = Fixture()
        await f.choose()
        f.drag()
        await f.coordinator.settle()
        f.clipboard.contents.append("text")
        f.coordinator.act(.delete)
        #expect(f.clipboard.contents.last == "text" && !f.notices.isUp)
    }

    @Test func deleteSaysWhenTheFileIsGone() async {
        let f = Fixture()
        f.coordinator.destination = .save
        await f.choose()
        f.drag()
        await f.coordinator.settle()
        await f.store.forget()
        f.coordinator.act(.delete)
        await f.coordinator.settle()
        #expect(f.notices.shown.last == .notDeleted && f.notices.thumbnail == nil)
    }

    @Test func savingFromTheCornerCanFail() async {
        let f = Fixture()
        await f.choose()
        f.drag()
        await f.coordinator.settle()
        await f.store.refuse()
        f.coordinator.act(.save)
        await f.coordinator.settle()
        #expect(f.notices.shown.last == .copiedNotSaved(folder: "Screenshots") && f.notices.thumbnail == nil)
        f.coordinator.act(.delete)
        #expect(f.clipboard.contents.last == "20 20 20 40", "the problem has no picture to act on")
    }

    @Test func copyingFromTheCornerCanFail() async {
        let f = Fixture()
        f.coordinator.destination = .save
        await f.choose()
        f.drag()
        await f.coordinator.settle()
        f.clipboard.works = false
        f.coordinator.act(.copy)
        #expect(f.notices.shown.last == .savedNotCopied(folder: "Screenshots") && f.notices.thumbnail == nil)
    }

    @Test func aProblemHasNoPictureToActOn() async {
        let f = Fixture()
        f.coordinator.destination = .save
        await f.store.refuse()
        await f.choose()
        f.drag()
        await f.coordinator.settle()
        #expect(f.notices.shown == [.copiedInstead(folder: "Screenshots")] && f.notices.thumbnail == nil)
    }

    @Test func closeDropAndTimeForgetTheCapture() async {
        for end in ["close", "dropped", "gone", "next"] {
            let f = Fixture()
            await f.choose()
            f.drag()
            await f.coordinator.settle()
            switch end {
            case "close": f.coordinator.act(.close)
            case "dropped": f.coordinator.dropped()
            case "gone": f.coordinator.gone()
            default:
                await f.choose()
                f.coordinator.back()
            }
            f.coordinator.act(.save)
            await f.coordinator.settle()
            #expect(await f.store.files.isEmpty, "\(end)")
            if end != "gone" { #expect(!f.notices.isUp, "\(end)") }
        }
    }

    // MARK: Text

    @Test func textIsReadFromTheChosenAreaAndCopiedAsText() async {
        let f = Fixture()
        f.coordinator.destination = .copyAndSave
        let before = f.coordinator.previousArea
        f.coordinator.trigger(.text)
        await f.wait { f.overlay.shows > 0 }
        f.drag()
        await f.coordinator.settle()
        #expect(f.reader.asked == ["20 20 20 40"])
        #expect(f.clipboard.text == ["Hello\nWorld"] && f.notices.shown == [.copiedText(lines: 2)] && f.notices.thumbnail == nil)
        #expect(await f.store.files.isEmpty && f.coordinator.previousArea == before, "no file, and the previous area stays")
    }

    @Test func aCodeWinsOverTheTextAroundIt() async {
        let f = Fixture()
        f.reader.answer = ReadText(lines: ["Scan me"], codes: ["https://example.com"])
        f.coordinator.trigger(.text)
        await f.wait { f.overlay.shows > 0 }
        f.drag()
        await f.coordinator.settle()
        #expect(f.clipboard.text == ["https://example.com"] && f.notices.shown == [.copiedCode("https://example.com")])
    }

    @Test(arguments: [(ReadText?.some(ReadText()), CaptureNotice.noText), (nil, .notRead)])
    func nothingReadLeavesTheClipboard(_ answer: ReadText?, _ notice: CaptureNotice) async {
        let f = Fixture()
        f.reader.answer = answer
        f.coordinator.trigger(.text)
        await f.wait { f.overlay.shows > 0 }
        f.drag()
        await f.coordinator.settle()
        #expect(f.clipboard.contents == ["before"] && f.notices.shown == [notice])
    }

    @Test func readingThatTakesTooLongIsGivenUp() async {
        let f = Fixture(reading: 0.05)
        f.reader.delay = .seconds(5)
        f.coordinator.trigger(.text)
        await f.wait { f.overlay.shows > 0 }
        f.drag()
        await f.coordinator.settle()
        #expect(f.notices.shown == [.notRead] && f.clipboard.contents == ["before"], "\(f.notices.shown) \(f.overlay.shows) \(f.reader.asked)")
    }

    @Test func anOrdinaryCaptureAfterTextIsAPictureAgain() async {
        let f = Fixture()
        f.coordinator.trigger(.text)
        await f.wait { f.overlay.shows > 0 }
        f.drag()
        await f.coordinator.settle()
        await f.choose()
        f.drag()
        await f.coordinator.settle()
        #expect(f.clipboard.contents.last == "20 20 20 40" && f.reader.asked.count == 1)
    }

    // MARK: Pin

    @Test func pinTakesThePictureOutOfTheCornerAndPinsItWhereItWas() async {
        let f = Fixture()
        await f.choose()
        f.drag()
        await f.coordinator.settle()
        f.coordinator.act(.pin)
        #expect(f.notices.isUp == false && f.clipboard.contents == ["before", "20 20 20 40"])
        let pin = f.pins.pinned.first
        #expect(f.pins.pinned.count == 1 && pin?.frame == CGRect(x: 10, y: 10, width: 10, height: 20) && pin?.display.id == 1)
        #expect(pin.map { String(decoding: $0.png, as: UTF8.self) } == "20 20 20 40")
        f.coordinator.act(.pin)
        #expect(f.pins.pinned.count == 1, "the corner is gone, so nothing more to pin")
    }

    // MARK: Edit

    @Test func clickingThePictureEditsItAndAnEditedCaptureIsCopied() async {
        let f = Fixture()
        await f.choose()
        f.drag()
        await f.coordinator.settle()
        f.coordinator.edit()
        #expect(f.notices.isUp == false && f.pins.edited.count == 1 && f.pins.edited.first?.frame == CGRect(x: 10, y: 10, width: 10, height: 20))
        guard let edited = f.pins.edited.first else { return }
        f.coordinator.deliverEdited(edited.picture, display: edited.display)
        await f.coordinator.settle()
        #expect(f.clipboard.contents.last == "all \(edited.picture.image.width)" && f.notices.shown.last == .copied)
        #expect(f.notices.thumbnail?.actions == [.save, .pin, .delete, .close])
    }
}
