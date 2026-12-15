import CoreGraphics

/// The two captures a shortcut or the menu can start.
public enum CaptureKind: String, CaseIterable, Sendable {
    case area, fullScreen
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
    /// The display is the one the pointer is on, where the size is shown.
    case window(CGRect, display: UInt32)
}

/// The course of one capture, from the shortcut to what is delivered. Knows no pictures.
public struct CaptureMachine: Sendable {
    /// The mouse button has gone down on a display.
    private struct Press: Equatable, Sendable {
        var display: DisplaySnapshot
        var start: CGPoint
        var current: CGPoint
        var isDown = true

        var selection: CGRect { SelectionGeometry.selection(from: start, to: current, on: display) }
    }

    private enum State: Equatable, Sendable {
        case idle
        /// The press is one that came before the picture.
        case freezingAll(Press?)
        case freezingOne(DisplaySnapshot)
        case choosingArea
        case dragging(Press)
        /// With the window the button went down on.
        case choosingWindow(pressed: ScreenWindow?)
    }

    public enum Mode: Equatable, Sendable { case area, window }

    public enum Input: Equatable, Sendable {
        case trigger(CaptureKind, displays: [DisplaySnapshot], pointer: CGPoint)
        /// The pictures are there. Windows are nil when macOS did not say which there are.
        case frozen(session: Int, windows: [ScreenWindow]?)
        case failed(session: Int)
        case pointerDown(CGPoint, display: UInt32)
        case pointerMoved(CGPoint)
        case pointerUp(CGPoint)
        case space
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
        case hide
        case deliver(CaptureTarget)
        case reportFailure
    }

    private var state = State.idle
    public private(set) var session = 0
    private var displays: [DisplaySnapshot] = []
    private var windows: [ScreenWindow]?
    private var pointer = CGPoint.zero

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
        case .trigger(let kind, let displays, let pointer): return start(kind, displays, pointer)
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
        case .space: return changeMode()
        case .back: return back()
        // A full screen needs nothing from the user any more, so nothing gets in its way.
        case .interrupted: return isChoosing ? end() : []
        }
    }

    private mutating func start(_ kind: CaptureKind, _ displays: [DisplaySnapshot], _ pointer: CGPoint) -> [Effect] {
        guard isIdle else { return [] }
        guard let current = displays.first(where: { $0.contains(pointer) }) ?? displays.first else { return [.reportFailure] }
        session += 1
        self.displays = displays
        self.pointer = pointer
        windows = nil
        switch kind {
        case .area:
            state = .freezingAll(nil)
            return [.cover(displays), .setMode(.area), .freeze(session: session, displays: displays)]
        case .fullScreen:
            state = .freezingOne(current)
            return [.freeze(session: session, displays: [current])]
        }
    }

    private mutating func frozen(_ windows: [ScreenWindow]?) -> [Effect] {
        switch state {
        case .freezingOne(let display):
            state = .idle
            return [.deliver(.display(display))]
        case .freezingAll(let press):
            self.windows = windows.map(WindowChoice.candidates)
            guard let press, SelectionGeometry.isLargeEnough(press.selection) || press.isDown else {
                state = .choosingArea
                return [.showPictures]
            }
            // A drag that was over before the picture came.
            guard press.isDown else { return deliver(.area(press.selection, on: press.display)) }
            state = .dragging(press)
            return [.showPictures, highlight(press)]
        default:
            return []
        }
    }

    private mutating func pointerDown(_ point: CGPoint, _ id: UInt32) -> [Effect] {
        pointer = point
        guard let display = displays.first(where: { $0.id == id }) else { return [] }
        let press = Press(display: display, start: point, current: point)
        switch state {
        case .freezingAll:
            state = .freezingAll(press)
            return []
        case .choosingArea:
            state = .dragging(press)
            return [highlight(press)]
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
        case .dragging(var press):
            press.current = point
            state = .dragging(press)
            return [highlight(press)]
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
        case .dragging(var press):
            press.current = point
            guard SelectionGeometry.isLargeEnough(press.selection) else {
                state = .choosingArea
                return [.highlight(nil)]
            }
            return deliver(.area(press.selection, on: press.display))
        case .choosingWindow(let pressed):
            state = .choosingWindow(pressed: nil)
            guard let pressed, pressed == windowUnderPointer, let display = displayUnderPointer else { return [highlightWindow()] }
            return deliver(.window(pressed, on: display))
        default:
            return []
        }
    }

    private mutating func changeMode() -> [Effect] {
        switch state {
        case .choosingArea where windows != nil:
            state = .choosingWindow(pressed: nil)
            return [.setMode(.window), highlightWindow()]
        case .choosingWindow:
            state = .choosingArea
            return [.setMode(.area), .highlight(nil)]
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
            return [.highlight(nil)]
        default: return end()
        }
    }

    private mutating func end() -> [Effect] {
        state = .idle
        return [.hide]
    }

    /// The live screen comes back first.
    private mutating func deliver(_ target: CaptureTarget) -> [Effect] { end() + [.deliver(target)] }

    private var displayUnderPointer: DisplaySnapshot? { displays.first { $0.contains(pointer) } }
    private var windowUnderPointer: ScreenWindow? { WindowChoice.window(at: pointer, in: windows ?? []) }

    private func highlight(_ press: Press) -> Effect {
        // A click that has not moved yet selects nothing.
        press.start == press.current ? .highlight(nil) : .highlight(.area(press.selection, display: press.display.id))
    }

    private func highlightWindow() -> Effect {
        guard let window = windowUnderPointer, let display = displayUnderPointer else { return .highlight(nil) }
        return .highlight(.window(window.frame, display: display.id))
    }
}
