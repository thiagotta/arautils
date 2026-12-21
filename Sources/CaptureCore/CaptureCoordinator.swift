import AraCore
import CoreGraphics
import Foundation

/// Runs captures: feeds the machine and carries out what it decides.
@MainActor
public final class CaptureCoordinator {
    public struct Timing: Sendable {
        /// How long macOS may take for a picture. Until it is there, clicks are ours and the
        /// keyboard is not, so waiting for ever would lock the user out.
        public var patience: TimeInterval = 3
        /// How long a confirmation that was just taken away may still be on the screen.
        public var clearing: TimeInterval = 0.05
        /// How long Vision may take to read an area.
        public var reading: TimeInterval = 3
        public init() {}
    }

    private let screen: ScreenReading
    private let overlay: CaptureOverlayPresenting
    private let notices: CaptureNoticePresenting
    private let encoder: CaptureEncoding
    private let clipboard: ClipboardWriting
    private let store: CaptureStoring
    private let reader: CaptureReading?
    /// Where pinned captures go; none in tests that do not pin.
    public weak var pins: CapturePinning?
    /// Where captures are edited.
    public weak var editor: CaptureEditing?
    private let timing: Timing
    private let now: () -> Date

    private var machine = CaptureMachine()
    private var pictures: [FrozenDisplay] = []
    private var delivery: Task<Void, Never>?
    /// Came up while the next capture was already under way, and is shown after it.
    private var waiting: (CaptureNotice, CapturedPicture?, DisplaySnapshot?, Thumbnail?)?
    /// The capture whose picture is in the corner, kept only while it is there.
    private var shown: Shown?
    private var summon: PerfSpan?
    /// What the session under way is for.
    private var kind = CaptureKind.area

    public var destination = CaptureDestination.copy
    public var folder: String?
    public var showsMagnifier = false
    public var adjustsBeforeCapturing = false
    /// Kept up to date by every area captured.
    public var previousArea: PreviousArea?
    /// Called with each area that is captured, for keeping it.
    public var onAreaCaptured: ((PreviousArea) -> Void)?

    public init(
        screen: ScreenReading, overlay: CaptureOverlayPresenting, notices: CaptureNoticePresenting, encoder: CaptureEncoding,
        clipboard: ClipboardWriting, store: CaptureStoring, reader: CaptureReading? = nil, timing: Timing = Timing(),
        now: @escaping () -> Date = { Date() }
    ) {
        self.reader = reader
        self.screen = screen
        self.overlay = overlay
        self.notices = notices
        self.encoder = encoder
        self.clipboard = clipboard
        self.store = store
        self.timing = timing
        self.now = now
    }

    /// Whether the screen is covered.
    public var isChoosing: Bool { machine.isChoosing }

    // MARK: Input

    public func trigger(_ kind: CaptureKind) {
        guard machine.isIdle else { return }
        let ready = PerfSpan("capture.ready")
        summon = PerfSpan("capture.summon")
        let displays = screen.displays
        Log.capture.info("Capture of \(kind.rawValue, privacy: .public) began on \(displays.count) display(s)")
        let options = CaptureOptions(showsMagnifier: showsMagnifier, adjusts: adjustsBeforeCapturing, previousArea: previousArea)
        self.kind = kind
        overlay.prepare(for: kind)
        send(.trigger(kind, displays: displays, pointer: screen.pointer, options: options))
        ready.end()
    }

    public func pointerDown(at point: CGPoint, display: UInt32) { send(.pointerDown(point, display: display)) }
    public func pointerMoved(to point: CGPoint) {
        let span = PerfSpan("capture.drag")
        send(.pointerMoved(point))
        span.end()
    }
    public func pointerUp(at point: CGPoint) { send(.pointerUp(point)) }
    public func doubleClick(at point: CGPoint) { send(.doubleClick(point)) }
    public func space() { send(.space) }
    public func spaceUp() { send(.spaceUp) }
    public func arrow(_ key: ArrowKey) {
        let span = PerfSpan("capture.key")
        send(.arrow(key))
        span.end()
    }
    /// Return or Enter.
    public func confirm() { send(.confirm) }
    public func modifiers(square: Bool, centred: Bool) { send(.modifiers(square: square, centred: centred)) }
    public func back() { send(.back) }
    /// Ends choosing without a capture.
    public func interrupt() {
        if machine.isChoosing { Log.capture.info("Capture ended by an interruption") }
        send(.interrupted)
    }

    /// Returns once everything chosen so far has been delivered. For tests and live checks.
    public func settle() async {
        await delivery?.value
        await acting?.value
    }

    // MARK: The picture in the corner

    private struct Shown {
        let png: Data, preview: CapturedPicture, picture: CapturedPicture, frame: CGRect?, date: Date, display: DisplaySnapshot, folder: String?
        var change: Int?, path: String?

        var thumbnail: Thumbnail {
            Thumbnail(
                actions: ThumbnailAction.available(copied: change != nil, saved: path != nil), png: png,
                fileName: CaptureFileName.name(at: date, attempt: 1), path: path
            )
        }
    }

    private var acting: Task<Void, Never>?

    /// A button of the picture in the corner.
    public func act(_ action: ThumbnailAction) {
        guard var capture = shown else { return }
        let folderName = store.name(of: capture.folder)
        Log.capture.info("Capture in the corner: \(action.rawValue, privacy: .public)")
        switch action {
        case .copy:
            capture.change = clipboard.write(png: capture.png)
            guard capture.change != nil else { return replace(with: .savedNotCopied(folder: folderName), display: capture.display) }
            showAgain(capture)
        case .save:
            acting = Task {
                capture.path = await store.save(capture.png, at: capture.date, in: capture.folder)
                // Another capture, or Close, came first.
                guard shown?.date == capture.date else { return }
                guard capture.path != nil else { return replace(with: .copiedNotSaved(folder: folderName), display: capture.display) }
                showAgain(capture)
            }
        case .showInFinder:
            if let path = capture.path { store.reveal(path) }
            removePicture()
        case .delete:
            removePicture()
            if let change = capture.change { _ = clipboard.clear(ifUnchangedSince: change) }
            guard let path = capture.path else { return }
            acting = Task {
                if await !store.trash(path) { report(.notDeleted, nil, capture.display) }
            }
        case .pin:
            removePicture()
            pins?.pin(PinRequest(picture: capture.picture, png: capture.png, frame: capture.frame, display: capture.display))
        case .close:
            removePicture()
        }
    }

    /// The picture was clicked: the capture goes to the editor.
    public func edit() {
        guard let capture = shown else { return }
        Log.capture.info("Capture in the corner: edit")
        removePicture()
        editor?.edit(PinRequest(picture: capture.picture, png: capture.png, frame: capture.frame, display: capture.display))
    }

    /// An edited capture, delivered as a new one that is copied, with its picture in the corner.
    public func deliverEdited(_ picture: CapturedPicture, display: DisplaySnapshot) {
        let before = delivery, folder = self.folder, date = now()
        delivery = Task {
            await before?.value
            guard let encoded = await encoder.encode(picture, pixels: nil) else { return report(.captureFailed, nil, display) }
            await hand(over: encoded, to: .copy, in: folder, at: date, from: display, frame: nil)
        }
    }

    /// The picture was dropped somewhere that took it.
    public func dropped() { removePicture() }

    /// The picture left the corner by itself.
    public func gone() { shown = nil }

    private func showAgain(_ capture: Shown) {
        shown = capture
        let notice = CaptureNotice.result(.copyAndSave, copied: capture.change != nil, saved: capture.path != nil, folder: store.name(of: capture.folder))
        report(notice, capture.preview, capture.display, thumbnail: capture.thumbnail)
    }

    private func replace(with problem: CaptureNotice, display: DisplaySnapshot) {
        shown = nil
        report(problem, nil, display)
    }

    private func removePicture() {
        shown = nil
        _ = notices.dismiss()
    }

    private func send(_ input: CaptureMachine.Input) {
        for effect in machine.handle(input) { run(effect) }
        guard machine.isIdle else { return }
        pictures = []
        if let (notice, preview, display, thumbnail) = waiting {
            waiting = nil
            notices.show(notice, preview: preview, on: display, thumbnail: thumbnail)
        }
    }

    // MARK: Effects

    private func run(_ effect: CaptureMachine.Effect) {
        switch effect {
        case .cover(let displays): overlay.cover(displays)
        case .freeze(let session, let displays): freeze(displays, session: session)
        case .showPictures:
            overlay.show(pictures)
            endSummon()
        case .setMode(let mode): overlay.setMode(mode)
        case .highlight(let highlight): overlay.highlight(highlight)
        case .magnifier(let focus): overlay.magnify(focus)
        case .movePointer(let point): screen.movePointer(to: point)
        case .hide:
            let span = PerfSpan("capture.dismiss")
            overlay.hide()
            span.end()
            endSummon()
        case .deliver(let target):
            if kind == .text {
                Log.capture.info("Reading \(Self.describe(target), privacy: .public)")
                return read(target)
            }
            Log.capture.info("Delivering \(Self.describe(target), privacy: .public)")
            if case .area(let rect, let display) = target {
                let area = PreviousArea(rect, on: display)
                previousArea = area
                onAreaCaptured?(area)
            }
            deliver(target)
        case .reportFailure:
            Log.capture.error("Capture failed: the screen could not be frozen in time")
            endSummon()
            report(.captureFailed, nil, nil)
        case .reportAreaGone:
            report(.previousAreaGone, nil, nil)
        }
    }

    private static func describe(_ target: CaptureTarget) -> String {
        switch target {
        case .area(let rect, _): "an area of \(Int(rect.width)) × \(Int(rect.height)) points"
        case .window(let window, _): "window \(window.id)"
        case .display: "the full screen"
        }
    }

    private func endSummon() {
        guard let span = summon.take() else { return }
        span.end()
    }

    private func freeze(_ displays: [DisplaySnapshot], session: Int) {
        waiting = nil
        let wasShowing = notices.dismiss()
        shown = nil
        Task {
            if wasShowing { try? await Task.sleep(for: .seconds(timing.clearing)) }
            // Both at the same moment, so that the windows are where the picture shows them.
            async let windows = screen.windows()
            do {
                let frozen = try await screen.freeze(displays)
                let found = await windows
                // Ended, or given up on, in the meantime.
                guard machine.session == session, !machine.isIdle else { return }
                if found == nil { Log.capture.error("macOS did not list the windows; only areas can be chosen") }
                pictures = frozen
                send(.frozen(session: session, windows: found))
            } catch {
                Log.capture.error("Could not freeze the screen: \(String(describing: error), privacy: .public)")
                send(.failed(session: session))
            }
        }
        Task {
            try? await Task.sleep(for: .seconds(timing.patience))
            send(.failed(session: session))
        }
    }

    /// One after the other, so that what was captured last is on the clipboard in the end.
    private func deliver(_ target: CaptureTarget) {
        let before = delivery, frozen = pictures.first { $0.display.id == target.display.id }
        let destination = self.destination, folder = self.folder, date = now()
        let window: Task<CapturedPicture?, Never>? = if case .window(let window, _) = target {
            // Asked for now, not after an earlier capture is done.
            Task { await Self.firstAnswer(within: timing.patience) { [screen] in await screen.picture(ofWindow: window.id) } }
        } else { nil }
        delivery = Task {
            let span = PerfSpan("capture.deliver")
            let alone = await window?.value
            await before?.value
            let encoded = await encode(target, alone: alone, frozen: frozen)
            if let encoded {
                await hand(over: encoded, to: destination, in: folder, at: date, from: target.display, frame: Self.frame(of: target))
            } else {
                report(.captureFailed, nil, target.display)
            }
            span.end()
        }
    }

    private func encode(_ target: CaptureTarget, alone: CapturedPicture?, frozen: FrozenDisplay?) async -> EncodedCapture? {
        guard let (picture, pixels) = Self.source(target, alone: alone, frozen: frozen) else { return nil }
        return await encoder.encode(picture, pixels: pixels)
    }

    /// The window by itself, or the pixels to cut from the frozen display.
    private static func source(_ target: CaptureTarget, alone: CapturedPicture?, frozen: FrozenDisplay?) -> (CapturedPicture, CGRect?)? {
        if let alone { return (alone, nil) }
        guard let frozen else { return nil }
        let pixels: CGRect? = switch target {
        case .area(let area, let display): SelectionGeometry.pixels(of: area, on: display)
        case .window(let window, let display): SelectionGeometry.pixels(of: window.frame, on: display)
        case .display: nil
        }
        return (CapturedPicture(image: frozen.image, scale: frozen.display.scale), pixels)
    }

    /// Reads what is in the target and copies it as text; the picture goes nowhere.
    private func read(_ target: CaptureTarget) {
        let before = delivery, frozen = pictures.first { $0.display.id == target.display.id }
        let window: Task<CapturedPicture?, Never>? = if case .window(let window, _) = target {
            Task { await Self.firstAnswer(within: timing.patience) { [screen] in await screen.picture(ofWindow: window.id) } }
        } else { nil }
        delivery = Task {
            let span = PerfSpan("capture.read")
            await readAndCopy(target, window: window, before: before, frozen: frozen)
            span.end()
        }
    }

    private func readAndCopy(_ target: CaptureTarget, window: Task<CapturedPicture?, Never>?, before: Task<Void, Never>?, frozen: FrozenDisplay?) async {
        let alone = await window?.value
        await before?.value
        guard let (picture, pixels) = Self.source(target, alone: alone, frozen: frozen) else {
            return report(.captureFailed, nil, target.display)
        }
        async let preview = encoder.preview(picture, pixels: pixels)
        let found = await Self.firstAnswer(within: timing.reading) { [reader] () async -> ReadText? in
            await reader?.read(picture, pixels: pixels)
        }
        guard let found else { return report(.notRead, nil, target.display) }
        let notice = found.notice
        if let text = found.clipboardText, clipboard.write(text: text) == nil { return report(.notCopied, nil, target.display) }
        report(notice, notice.isProblem ? nil : await preview, target.display)
    }

    /// Where the target was on screen; nil for a whole display.
    private static func frame(of target: CaptureTarget) -> CGRect? {
        switch target {
        case .area(let area, _): area
        case .window(let window, _): window.frame
        case .display: nil
        }
    }

    private func hand(
        over capture: EncodedCapture, to destination: CaptureDestination, in folder: String?, at date: Date, from display: DisplaySnapshot,
        frame: CGRect?
    ) async {
        var change = destination.copies ? clipboard.write(png: capture.png) : nil
        let path = destination.saves ? await store.save(capture.png, at: date, in: folder) : nil
        if !destination.copies, path == nil { change = clipboard.write(png: capture.png) }
        let notice = CaptureNotice.result(destination, copied: change != nil, saved: path != nil, folder: store.name(of: folder))
        guard !notice.isProblem else { return report(notice, nil, display) }
        shown = Shown(
            png: capture.png, preview: capture.preview, picture: capture.picture, frame: frame, date: date, display: display, folder: folder,
            change: change, path: path
        )
        report(notice, capture.preview, display, thumbnail: shown?.thumbnail)
    }

    private func report(_ notice: CaptureNotice, _ preview: CapturedPicture?, _ display: DisplaySnapshot?, thumbnail: Thumbnail? = nil) {
        if notice.isProblem {
            Log.capture.error("\(notice.text, privacy: .public)")
        } else {
            Log.capture.info("\(notice.text, privacy: .private)")
        }
        if machine.isIdle {
            notices.show(notice, preview: preview, on: display, thumbnail: thumbnail)
        } else {
            // It would lie on the frozen screen, or get into the next picture.
            waiting = (notice, preview, display, thumbnail)
        }
    }

    /// Nil when the answer takes too long. The work itself cannot be stopped; its answer is dropped.
    private static func firstAnswer<Answer: Sendable>(
        within seconds: TimeInterval, _ work: @escaping @MainActor () async -> Answer?
    ) async -> Answer? {
        await withCheckedContinuation { continuation in
            var pending: CheckedContinuation<Answer?, Never>? = continuation
            func finish(_ answer: Answer?) {
                pending?.resume(returning: answer)
                pending = nil
            }
            Task { @MainActor in finish(await work()) }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(seconds))
                finish(nil)
            }
        }
    }
}
