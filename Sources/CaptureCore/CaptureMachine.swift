import CoreGraphics

/// The captures a shortcut or the menu can start.
public enum CaptureKind: String, CaseIterable, Sendable {
    case area, fullScreen, previousArea
    /// Chosen like an area; what is in it is read instead of captured.
    case text

    /// Whether the user chooses what to capture.
    public var chooses: Bool { self == .area || self == .text }
}

/// What a capture is to do besides the usual, read from the settings when it starts.
public struct CaptureOptions: Equatable, Sendable {
    public var showsMagnifier: Bool
    /// Releasing a selection keeps it for adjusting, instead of capturing it.
    public var adjusts: Bool
    public var previousArea: PreviousArea?

    public init(showsMagnifier: Bool = false, adjusts: Bool = false, previousArea: PreviousArea? = nil) {
        self.showsMagnifier = showsMagnifier
        self.adjusts = adjusts
        self.previousArea = previousArea
    }
}

/// What the user chose.
public enum CaptureTarget: Equatable, Sendable {
    /// Whole pixels of one display.
    case area(CGRect, on: DisplaySnapshot)
    /// The display is the one it was clicked on.
    case window(ScreenWindow, on: DisplaySnapshot)
    case display(DisplaySnapshot)

    public var display: DisplaySnapshot {
        switch self {
        case .area(_, let display), .window(_, let display), .display(let display): display
        }
    }
}

/// What stands out on the frozen screen.
public enum CaptureHighlight: Equatable, Sendable {
    case area(CGRect, display: UInt32)
    /// With handles, kept for adjusting.
    case adjusting(CGRect, display: UInt32)
    /// The display is the one the pointer is on, where the size is shown.
    case window(CGRect, display: UInt32)
}

/// Where the magnifier looks.
public struct MagnifierFocus: Equatable, Sendable {
    public let point: CGPoint
    public let display: UInt32

    public init(point: CGPoint, display: UInt32) {
        self.point = point
        self.display = display
    }
}

/// An arrow key, with what was held.
public struct ArrowKey: Equatable, Sendable {
    public let dx: Int, dy: Int
    /// ⇧: ten pixels instead of one.
    public let large: Bool
    /// ⌥: the edge instead of the whole.
    public let edge: Bool

    public init(dx: Int, dy: Int, large: Bool = false, edge: Bool = false) {
        self.dx = dx
        self.dy = dy
        self.large = large
        self.edge = edge
    }
}

/// The course of one capture, from the shortcut to what is delivered. Knows no pictures.
public struct CaptureMachine: Sendable {
    /// The mouse button, or Return, has gone down on a display.
    private struct Press: Equatable, Sendable {
        var display: DisplaySnapshot
        var start: CGPoint
        var current: CGPoint
        var isDown = true
        var square = false
        var centred = false
        /// Where the pointer was when Space went down, or last moved with it held.
        var movingFrom: CGPoint?
        /// Begun by Return, so ended by Return and not by the button.
        var byKeys = false

        var selection: CGRect {
            SelectionGeometry.selection(from: start, to: current, square: square, centred: centred, on: display)
        }
    }

    /// A selection kept for adjusting.
    private struct Adjustment: Equatable, Sendable {
        enum Grip: Equatable, Sendable {
            case move(from: CGPoint, original: CGRect)
            case handle(SelectionHandle, original: CGRect)
        }

        var rect: CGRect
        var display: DisplaySnapshot
        var grip: Grip?
    }

    private enum State: Equatable, Sendable {
        case idle
        /// The press is one that came before the picture.
        case freezingAll(Press?)
        case freezingOne(CaptureTarget)
        case choosingArea
        case dragging(Press)
        case adjusting(Adjustment)
        /// With the window the button went down on.
        case choosingWindow(pressed: ScreenWindow?)
    }

    public enum Mode: Equatable, Sendable { case area, window, adjust }

    public enum Input: Equatable, Sendable {
        case trigger(CaptureKind, displays: [DisplaySnapshot], pointer: CGPoint, options: CaptureOptions = CaptureOptions())
        /// The pictures are there. Windows are nil when macOS did not say which there are.
        case frozen(session: Int, windows: [ScreenWindow]?)
        case failed(session: Int)
        case pointerDown(CGPoint, display: UInt32)
        case pointerMoved(CGPoint)
        case pointerUp(CGPoint)
        /// The second click of a double-click.
        case doubleClick(CGPoint)
        /// Space going down.
        case space
        case spaceUp
        case arrow(ArrowKey)
        /// Return or Enter.
        case confirm
        /// ⇧ and ⌥ as they are now.
        case modifiers(square: Bool, centred: Bool)
        /// Escape or a right-click.
        case back
        /// Displays, Space, keyboard, sleep, or the switcher.
        case interrupted
    }

    public enum Effect: Equatable, Sendable {
        /// Clear, so that clicks are ours from now on.
        case cover([DisplaySnapshot])
        case freeze(session: Int, displays: [DisplaySnapshot])
        case showPictures
        case setMode(Mode)
        case highlight(CaptureHighlight?)
        case magnifier(MagnifierFocus?)
        /// The real pointer, moved by a key.
        case movePointer(CGPoint)
        case hide
        case deliver(CaptureTarget)
        case reportFailure
        /// The previous area is on a display that is gone, and fits nowhere else.
        case reportAreaGone
    }

    private var state = State.idle
    public private(set) var session = 0
    private var displays: [DisplaySnapshot] = []
    private var windows: [ScreenWindow]?
    private var pointer = CGPoint.zero
    private var options = CaptureOptions()
    private var square = false, centred = false

    public init() {}

    public var isIdle: Bool { state == .idle }
    /// Whether the screen is covered, for anything that must not come up meanwhile.
    public var isChoosing: Bool {
        switch state {
        case .idle, .freezingOne: false
        default: true
        }
    }

    public mutating func handle(_ input: Input) -> [Effect] {
        switch input {
        case .trigger(let kind, let displays, let pointer, let options): return start(kind, displays, pointer, options)
        case .frozen(let session, let windows): return session == self.session ? frozen(windows) : []
        case .failed(let session):
            guard session == self.session else { return [] }
            switch state {
            case .freezingAll: return end() + [.reportFailure]
            case .freezingOne:
                state = .idle
                return [.reportFailure]
            default: return []
            }
        case .pointerDown(let point, let display): return pointerDown(point, display)
        case .pointerMoved(let point): return pointerMoved(point)
        case .pointerUp(let point): return pointerUp(point)
        case .doubleClick(let point):
            guard case .adjusting(let adjustment) = state, adjustment.rect.contains(point) else { return [] }
            return deliver(.area(adjustment.rect, on: adjustment.display))
        case .space: return spaceDown()
        case .spaceUp:
            guard case .dragging(var press) = state else { return [] }
            press.movingFrom = nil
            state = .dragging(press)
            return []
        case .arrow(let key): return arrow(key)
        case .confirm: return confirm()
        case .modifiers(let square, let centred): return modifiers(square, centred)
        case .back: return back()
        // A full screen needs nothing from the user any more, so nothing gets in its way.
        case .interrupted: return isChoosing ? end() : []
        }
    }

    // MARK: Starting

    private mutating func start(_ kind: CaptureKind, _ displays: [DisplaySnapshot], _ pointer: CGPoint, _ options: CaptureOptions) -> [Effect] {
        guard isIdle else { return [] }
        guard let current = displays.first(where: { $0.contains(pointer) }) ?? displays.first else { return [.reportFailure] }
        let target: CaptureTarget
        switch kind {
        case .area, .text, .fullScreen: target = .display(current)
        case .previousArea:
            guard let area = options.previousArea else { return [] }
            guard let (rect, display) = area.place(on: displays, pointer: pointer) else { return [.reportAreaGone] }
            target = .area(rect, on: display)
        }
        session += 1
        self.displays = displays
        self.pointer = pointer
        self.options = options
        windows = nil
        square = false
        centred = false
        guard kind.chooses else {
            state = .freezingOne(target)
            return [.freeze(session: session, displays: [target.display])]
        }
        state = .freezingAll(nil)
        return [.cover(displays), .setMode(.area), .freeze(session: session, displays: displays)]
    }

    private mutating func frozen(_ windows: [ScreenWindow]?) -> [Effect] {
        switch state {
        case .freezingOne(let target):
            state = .idle
            return [.deliver(target)]
        case .freezingAll(let press):
            self.windows = windows.map(WindowChoice.candidates)
            guard let press, SelectionGeometry.isLargeEnough(press.selection) || press.isDown else {
                state = .choosingArea
                return [.showPictures] + magnifier()
            }
            // A drag that was over before the picture came.
            guard press.isDown else { return options.adjusts ? [.showPictures] + finish(press) : finish(press) }
            state = .dragging(press)
            return [.showPictures, highlight(press)] + magnifier()
        default:
            return []
        }
    }

    // MARK: Pointer

    private mutating func pointerDown(_ point: CGPoint, _ id: UInt32) -> [Effect] {
        pointer = point
        guard let display = displays.first(where: { $0.id == id }) else { return [] }
        let press = Press(display: display, start: point, current: point, square: square, centred: centred)
        switch state {
        case .freezingAll:
            state = .freezingAll(press)
            return []
        case .choosingArea:
            state = .dragging(press)
            return [highlight(press)]
        case .adjusting(var adjustment):
            if adjustment.display == display, let handle = SelectionHandle.handle(at: point, of: adjustment.rect) {
                adjustment.grip = .handle(handle, original: adjustment.rect)
            } else if adjustment.display == display, adjustment.rect.contains(point) {
                adjustment.grip = .move(from: point, original: adjustment.rect)
            } else {
                // Outside: a new selection.
                state = .dragging(press)
                return [.setMode(.area), highlight(press)] + magnifier()
            }
            state = .adjusting(adjustment)
            if case .handle = adjustment.grip { return magnifier() }
            return []
        case .choosingWindow:
            state = .choosingWindow(pressed: windowUnderPointer)
            return []
        case .idle, .freezingOne, .dragging:
            return []
        }
    }

    private mutating func pointerMoved(_ point: CGPoint) -> [Effect] {
        pointer = point
        switch state {
        case .freezingAll(var press?) where press.isDown:
            press.current = point
            state = .freezingAll(press)
            return []
        case .choosingArea:
            return magnifier()
        case .dragging(var press):
            if let from = press.movingFrom {
                // Space held: start and end move together, and the selection stays on its display.
                let shift = SelectionGeometry.allowedShift(of: press.selection, by: CGVector(dx: point.x - from.x, dy: point.y - from.y), on: press.display)
                press.start.x += shift.dx
                press.start.y += shift.dy
                press.current.x += shift.dx
                press.current.y += shift.dy
                press.movingFrom = point
            } else {
                press.current = point
            }
            state = .dragging(press)
            return [highlight(press)] + magnifier()
        case .adjusting(var adjustment):
            guard let grip = adjustment.grip else { return [] }
            switch grip {
            case .move(let from, let original):
                // In whole pixels, so that the edges stay on them.
                let scale = adjustment.display.scale
                let wanted = CGVector(dx: ((point.x - from.x) * scale).rounded() / scale, dy: ((point.y - from.y) * scale).rounded() / scale)
                let shift = SelectionGeometry.allowedShift(of: original, by: wanted, on: adjustment.display)
                adjustment.rect = original.offsetBy(dx: shift.dx, dy: shift.dy)
                state = .adjusting(adjustment)
                return [adjustingHighlight(adjustment)]
            case .handle(let handle, let original):
                adjustment.rect = handle.dragged(original, to: point, square: square, on: adjustment.display)
                state = .adjusting(adjustment)
                return [adjustingHighlight(adjustment)] + magnifier()
            }
        case .choosingWindow:
            return [highlightWindow()]
        default:
            return []
        }
    }

    private mutating func pointerUp(_ point: CGPoint) -> [Effect] {
        pointer = point
        switch state {
        case .freezingAll(var press?) where press.isDown:
            press.current = point
            press.isDown = false
            state = .freezingAll(press)
            return []
        case .dragging(let press) where !press.byKeys:
            // Where it was let go counts, moving or not.
            _ = pointerMoved(point)
            guard case .dragging(let moved) = state else { return finish(press) }
            return finish(moved)
        case .adjusting(var adjustment):
            let hadHandle = if case .handle = adjustment.grip { true } else { false }
            adjustment.grip = nil
            state = .adjusting(adjustment)
            return hadHandle ? noMagnifier() : []
        case .choosingWindow(let pressed):
            state = .choosingWindow(pressed: nil)
            guard let pressed, pressed == windowUnderPointer, let display = displayUnderPointer else { return [highlightWindow()] }
            return deliver(.window(pressed, on: display))
        default:
            return []
        }
    }

    /// A selection let go: too small, kept for adjusting, or captured.
    private mutating func finish(_ press: Press) -> [Effect] {
        let rect = press.selection
        guard SelectionGeometry.isLargeEnough(rect) else {
            state = .choosingArea
            return [.highlight(nil)] + magnifier()
        }
        guard options.adjusts else { return deliver(.area(rect, on: press.display)) }
        let adjustment = Adjustment(rect: rect, display: press.display)
        state = .adjusting(adjustment)
        return [.setMode(.adjust), adjustingHighlight(adjustment)] + noMagnifier()
    }

    // MARK: Keys

    private mutating func spaceDown() -> [Effect] {
        switch state {
        case .choosingArea where windows != nil:
            state = .choosingWindow(pressed: nil)
            return [.setMode(.window), highlightWindow()] + noMagnifier()
        case .choosingWindow:
            state = .choosingArea
            return [.setMode(.area), .highlight(nil)] + magnifier()
        case .dragging(var press) where press.movingFrom == nil:
            press.movingFrom = pointer
            state = .dragging(press)
            return []
        default:
            return []
        }
    }

    private mutating func arrow(_ key: ArrowKey) -> [Effect] {
        let step = key.large ? 10 : 1
        switch state {
        case .choosingArea, .dragging:
            let display: DisplaySnapshot
            if case .dragging(let press) = state { display = press.display } else {
                guard let under = displayUnderPointer ?? displays.first else { return [] }
                display = under
            }
            let point = SelectionGeometry.pointer(pointer, movedBy: key.dx * step, key.dy * step, on: display)
            return [.movePointer(point)] + pointerMoved(point)
        case .adjusting(var adjustment) where adjustment.grip == nil:
            adjustment.rect = key.edge
                ? SelectionGeometry.resized(adjustment.rect, x: key.dx * step, y: key.dy * step, on: adjustment.display)
                : SelectionGeometry.nudged(adjustment.rect, x: key.dx * step, y: key.dy * step, on: adjustment.display)
            state = .adjusting(adjustment)
            return [adjustingHighlight(adjustment)]
        default:
            return []
        }
    }

    private mutating func confirm() -> [Effect] {
        switch state {
        case .choosingArea:
            guard let display = displayUnderPointer else { return [] }
            state = .dragging(Press(display: display, start: pointer, current: pointer, square: square, centred: centred, byKeys: true))
            return []
        case .dragging(let press) where press.byKeys:
            return finish(press)
        case .adjusting(let adjustment) where adjustment.grip == nil:
            return deliver(.area(adjustment.rect, on: adjustment.display))
        case .choosingWindow:
            guard let window = windowUnderPointer, let display = displayUnderPointer else { return [] }
            return deliver(.window(window, on: display))
        default:
            return []
        }
    }

    private mutating func modifiers(_ square: Bool, _ centred: Bool) -> [Effect] {
        self.square = square
        self.centred = centred
        switch state {
        case .freezingAll(var press?):
            press.square = square
            press.centred = centred
            state = .freezingAll(press)
            return []
        case .dragging(var press):
            guard press.square != square || press.centred != centred else { return [] }
            press.square = square
            press.centred = centred
            state = .dragging(press)
            return [highlight(press)]
        case .adjusting(var adjustment):
            guard case .handle(let handle, let original) = adjustment.grip else { return [] }
            adjustment.rect = handle.dragged(original, to: pointer, square: square, on: adjustment.display)
            state = .adjusting(adjustment)
            return [adjustingHighlight(adjustment)]
        default:
            return []
        }
    }

    private mutating func back() -> [Effect] {
        switch state {
        case .idle, .freezingOne: return []
        case .freezingAll(let press?) where press.isDown:
            state = .freezingAll(nil)
            return []
        case .dragging:
            state = .choosingArea
            return [.highlight(nil)] + magnifier()
        case .adjusting:
            state = .choosingArea
            return [.setMode(.area), .highlight(nil)] + magnifier()
        default: return end()
        }
    }

    // MARK: Ending

    private mutating func end() -> [Effect] {
        state = .idle
        return [.hide]
    }

    /// The live screen comes back first.
    private mutating func deliver(_ target: CaptureTarget) -> [Effect] { end() + [.deliver(target)] }

    // MARK: What is shown

    private var displayUnderPointer: DisplaySnapshot? { displays.first { $0.contains(pointer) } }
    private var windowUnderPointer: ScreenWindow? { WindowChoice.window(at: pointer, in: windows ?? []) }

    /// The magnifier at the pointer. No effect at all when it is switched off.
    private func magnifier() -> [Effect] {
        guard options.showsMagnifier else { return [] }
        return [.magnifier(displayUnderPointer.map { MagnifierFocus(point: pointer, display: $0.id) })]
    }

    private func noMagnifier() -> [Effect] { options.showsMagnifier ? [.magnifier(nil)] : [] }

    private func highlight(_ press: Press) -> Effect {
        // A click that has not moved yet selects nothing.
        press.start == press.current ? .highlight(nil) : .highlight(.area(press.selection, display: press.display.id))
    }

    private func adjustingHighlight(_ adjustment: Adjustment) -> Effect {
        .highlight(.adjusting(adjustment.rect, display: adjustment.display.id))
    }

    private func highlightWindow() -> Effect {
        guard let window = windowUnderPointer, let display = displayUnderPointer else { return .highlight(nil) }
        return .highlight(.window(window.frame, display: display.id))
    }
}
