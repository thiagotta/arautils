import AppKit
import AraDesign
import CaptureCore

/// Covers one display while the user chooses. Clear at first, and already taking every click.
final class OverlayPanel: NSPanel {
    /// Only once the picture is there: taking the keyboard could close a menu that is about to be
    /// captured.
    var takesKeyboard = false
    override var canBecomeKey: Bool { takesKeyboard }
    override var canBecomeMain: Bool { false }

    init(frame: NSRect) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        canHide = false
        animationBehavior = .none
        isReleasedWhenClosed = false
        isMovable = false
        acceptsMouseMovedEvents = true
        // Set explicitly, because a clear window otherwise lets clicks through.
        ignoresMouseEvents = false
        setFrame(frame, display: false)
    }

    /// The menu bar must not push it down.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

/// Covers the displays and passes on what the user does there.
@MainActor
public final class CaptureOverlayController: CaptureOverlayPresenting {
    private var panels: [(panel: OverlayPanel, view: OverlayView)] = []
    private var keyToken: NSObjectProtocol?

    public var onPointerDown: ((CGPoint, UInt32) -> Void)?
    public var onPointerMoved: ((CGPoint) -> Void)?
    public var onPointerUp: ((CGPoint) -> Void)?
    public var onDoubleClick: ((CGPoint) -> Void)?
    public var onSpace: (() -> Void)?
    public var onSpaceUp: (() -> Void)?
    public var onArrow: ((ArrowKey) -> Void)?
    public var onConfirm: (() -> Void)?
    public var onModifiers: ((_ square: Bool, _ centred: Bool) -> Void)?
    public var onBack: (() -> Void)?
    /// Something else took the keyboard.
    public var onKeyboardLost: (() -> Void)?

    /// Lets macOS show this app's pointer while another app is active.
    public var allowPointer: () -> Void = {}

    public init() {}

    public func cover(_ displays: [DisplaySnapshot]) {
        remove()
        allowPointer()
        let top = NSScreen.screens.first?.frame.height ?? 0
        panels = displays.map { display in
            let panel = OverlayPanel(frame: NSRect(
                x: display.frame.minX, y: top - display.frame.maxY, width: display.frame.width, height: display.frame.height
            ))
            let view = OverlayView(display: display)
            view.onPointerDown = { [weak self] in self?.onPointerDown?($0, display.id) }
            view.onPointerMoved = { [weak self] in self?.onPointerMoved?($0) }
            view.onPointerUp = { [weak self] in self?.onPointerUp?($0) }
            view.onDoubleClick = { [weak self] in self?.onDoubleClick?($0) }
            view.onSpace = { [weak self] in self?.onSpace?() }
            view.onSpaceUp = { [weak self] in self?.onSpaceUp?() }
            view.onArrow = { [weak self] in self?.onArrow?($0) }
            view.onConfirm = { [weak self] in self?.onConfirm?() }
            view.onModifiers = { [weak self] in self?.onModifiers?($0, $1) }
            view.onBack = { [weak self] in self?.onBack?() }
            panel.contentView = view
            panel.orderFrontRegardless()
            return (panel, view)
        }
        NSCursor.crosshair.set()
    }

    public func show(_ pictures: [FrozenDisplay]) {
        withoutAnimation {
            for (_, view) in panels {
                if let picture = pictures.first(where: { $0.display.id == view.display.id }) { view.show(picture.image) }
            }
        }
        CATransaction.flush()
        takeKeyboard()
        panels.first.map {
            let instructions = readsText ? OverlayView.textInstructions : OverlayView.instructions
            $0.view.setAccessibilityLabel(instructions)
            announce(instructions, from: $0.view)
        }
    }

    private var readsText = false
    public func prepare(for kind: CaptureKind) { readsText = kind == .text }

    public func setMode(_ mode: CaptureMachine.Mode) {
        panels.forEach { $0.view.mode = mode }
        if mode == .adjust, let view = panels.first?.view { announce(OverlayView.adjustingInstructions, from: view) }
    }
    public func magnify(_ focus: MagnifierFocus?) { panels.forEach { $0.view.magnify(focus) } }
    public func highlight(_ highlight: CaptureHighlight?) { panels.forEach { $0.view.highlight(highlight) } }

    public func hide() {
        remove()
        NSCursor.arrow.set()
    }

    /// One panel has the keyboard for all displays; clicks on the others do not take it away.
    private func takeKeyboard() {
        let pointer = NSEvent.mouseLocation
        guard let (panel, view) = panels.first(where: { $0.panel.frame.contains(pointer) }) ?? panels.first else { return }
        panel.takesKeyboard = true
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(view)
        // Now that it is key, the pointer follows the view.
        panel.invalidateCursorRects(for: view)
        view.updatePointer()
        keyToken = NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: panel, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.onKeyboardLost?() }
        }
    }

    private func remove() {
        // First, as a panel that goes loses the keyboard, too.
        keyToken.map(NotificationCenter.default.removeObserver)
        keyToken = nil
        for (panel, view) in panels {
            panel.orderOut(nil)
            view.clear()
        }
        panels = []
    }

    // MARK: For live checks

    public var isUp: Bool { panels.contains { $0.panel.isVisible } }
    public var hasKeyboard: Bool { panels.contains { $0.panel.isKeyWindow } }

    /// Hands the overlay a key press as if it had been typed.
    public func type(keyCode: UInt16, characters: String, modifiers: NSEvent.ModifierFlags = []) {
        guard let panel = panels.first(where: { $0.panel.isKeyWindow })?.panel, let key = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: panel.windowNumber, context: nil, characters: characters, charactersIgnoringModifiers: characters,
            isARepeat: false, keyCode: keyCode
        ) else { return }
        NSApp.sendEvent(key)
    }
}

extension CaptureOverlayController {
    /// Passes everything the user does on the overlay to the coordinator. Losing the keyboard is
    /// left to the owner.
    public func connect(to coordinator: CaptureCoordinator) {
        onPointerDown = { [weak coordinator] in coordinator?.pointerDown(at: $0, display: $1) }
        onPointerMoved = { [weak coordinator] in coordinator?.pointerMoved(to: $0) }
        onPointerUp = { [weak coordinator] in coordinator?.pointerUp(at: $0) }
        onDoubleClick = { [weak coordinator] in coordinator?.doubleClick(at: $0) }
        onSpace = { [weak coordinator] in coordinator?.space() }
        onSpaceUp = { [weak coordinator] in coordinator?.spaceUp() }
        onArrow = { [weak coordinator] in coordinator?.arrow($0) }
        onConfirm = { [weak coordinator] in coordinator?.confirm() }
        onModifiers = { [weak coordinator] in coordinator?.modifiers(square: $0, centred: $1) }
        onBack = { [weak coordinator] in coordinator?.back() }
    }
}

/// Has VoiceOver say something, whichever app is in front.
@MainActor
func announce(_ text: String, from element: Any) {
    NSAccessibility.post(
        element: element, notification: .announcementRequested,
        userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue]
    )
}
