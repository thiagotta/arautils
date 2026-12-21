import AppKit
import AraDesign
import CaptureCore

/// The frozen picture of one display with what is chosen on it. A drag only changes the paths of a
/// few layers and draws no picture.
final class OverlayView: NSView {
    let display: DisplaySnapshot
    var onPointerDown: ((CGPoint) -> Void)?
    var onPointerMoved: ((CGPoint) -> Void)?
    var onPointerUp: ((CGPoint) -> Void)?
    var onDoubleClick: ((CGPoint) -> Void)?
    var onSpace: (() -> Void)?
    var onSpaceUp: (() -> Void)?
    var onArrow: ((ArrowKey) -> Void)?
    var onConfirm: (() -> Void)?
    var onModifiers: ((_ square: Bool, _ centred: Bool) -> Void)?
    var onBack: (() -> Void)?

    private let root = CALayer()
    private let picture = CALayer()
    private let dimming = CAShapeLayer()
    private let tint = CALayer()
    private let outline = CAShapeLayer()
    private let edge = CAShapeLayer()
    private let label = CALayer()
    private let labelText = CATextLayer()
    private let handles = CAShapeLayer()
    private let handlesOutline = CAShapeLayer()
    private let magnifier: MagnifierLayer
    private var image: CGImage?
    /// The selection being adjusted, in the display's own coordinates.
    private var adjusting: CGRect?
    private var isGrabbing = false
    private let edgeWidth: CGFloat
    private let ringWidth: CGFloat

    var mode = CaptureMachine.Mode.area {
        didSet {
            guard mode != oldValue else { return }
            window?.invalidateCursorRects(for: self)
            updatePointer()
        }
    }

    init(display: DisplaySnapshot, edgeWidth: CGFloat = Tokens.captureEdgeWidth, ringWidth: CGFloat = Tokens.selectionRingWidth) {
        self.display = display
        self.edgeWidth = edgeWidth
        self.ringWidth = ringWidth
        magnifier = MagnifierLayer(scale: display.scale, edgeWidth: edgeWidth)
        super.init(frame: NSRect(origin: .zero, size: display.frame.size))
        root.isGeometryFlipped = true
        layer = root
        wantsLayer = true
        for layer in [picture, dimming, tint, outline, edge, handlesOutline, handles, label, magnifier] {
            layer.contentsScale = display.scale
            layer.isHidden = true
            root.addSublayer(layer)
        }
        picture.frame = bounds
        picture.contentsGravity = .resize
        picture.magnificationFilter = .nearest
        dimming.frame = bounds
        dimming.fillRule = .evenOdd
        dimming.fillColor = Tokens.Color.captureDim.cgColor
        for layer in [outline, edge] {
            layer.frame = bounds
            layer.fillColor = nil
        }
        for layer in [handles, handlesOutline] { layer.frame = bounds }
        handles.fillColor = Tokens.Color.captureEdge.cgColor
        handlesOutline.fillColor = nil
        handlesOutline.strokeColor = Tokens.Color.captureEdgeOutline.cgColor
        handlesOutline.lineWidth = 1 / display.scale
        outline.strokeColor = Tokens.Color.captureEdgeOutline.cgColor
        edge.strokeColor = Tokens.Color.captureEdge.cgColor
        label.backgroundColor = Tokens.Color.badgeFill.cgColor
        label.cornerRadius = SizeLabel.height / 2
        labelText.contentsScale = display.scale
        labelText.font = Tokens.Typeface.measure
        labelText.fontSize = Tokens.Typeface.measure.pointSize
        labelText.foregroundColor = NSColor.white.cgColor
        labelText.alignmentMode = .center
        label.addSublayer(labelText)
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel(Self.instructions)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    static let textInstructions = "Select the text: drag over it, or press Space and click a window. Escape cancels."
    static let instructions = "Capture area. Drag to select, or move with the arrow keys and press Return at each corner. Space to choose a window, Escape to cancel."
    static let adjustingInstructions = "Adjust the selection. Arrow keys move it, Option and arrow keys change its size, Return captures."

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    func show(_ image: CGImage) {
        withoutAnimation {
            picture.contents = image
            self.image = image
            picture.isHidden = false
            dimming.isHidden = false
            highlight(nil)
        }
    }

    /// Frees the picture, which is many megabytes.
    func clear() {
        withoutAnimation {
            picture.contents = nil
            magnifier.clear()
        }
        image = nil
    }

    /// The magnifier on this display, or none.
    func magnify(_ focus: MagnifierFocus?) {
        withoutAnimation {
            guard let focus, focus.display == display.id, let image else {
                magnifier.isHidden = true
                return
            }
            let local = CGPoint(x: focus.point.x - display.frame.minX, y: focus.point.y - display.frame.minY)
            magnifier.show(image, around: focus.point, on: display)
            magnifier.frame = MagnifierPlacement.frame(
                at: local, size: Tokens.Capture.magnifierSize, in: bounds, avoiding: label.isHidden ? nil : label.frame
            )
            magnifier.isHidden = false
        }
    }

    // MARK: What is chosen

    func highlight(_ highlight: CaptureHighlight?) {
        withoutAnimation {
            let whole = CGMutablePath(rect: bounds, transform: nil)
            var isWindow = false, showsSize = false, rect: CGRect?, hasHandles = false
            switch highlight {
            case .area(let area, let id) where id == display.id: (rect, showsSize) = (area, true)
            case .adjusting(let area, let id) where id == display.id: (rect, showsSize, hasHandles) = (area, true, true)
            // A window can lie on several displays, and each shows its part.
            case .window(let frame, let id) where frame.intersects(display.frame): (rect, showsSize, isWindow) = (frame, id == display.id, true)
            default: break
            }
            let hole = rect.map { $0.offsetBy(dx: -display.frame.minX, dy: -display.frame.minY) }
            if let hole { whole.addRect(hole.intersection(bounds)) }
            dimming.path = whole
            tint.isHidden = !isWindow
            outline.isHidden = hole == nil || isWindow
            edge.isHidden = hole == nil
            label.isHidden = hole == nil || !showsSize
            handles.isHidden = !hasHandles
            handlesOutline.isHidden = !hasHandles
            adjusting = hasHandles ? hole : nil
            guard let hole, let rect else { return }
            if hasHandles { placeHandles(around: rect) }
            if isWindow {
                tint.backgroundColor = Tokens.Color.selectionFill.cgColor
                tint.frame = hole
                stroke(edge, around: hole, width: ringWidth, inset: ringWidth / 2, color: Tokens.Color.selectionRing)
            } else {
                let hairline = 1 / display.scale
                stroke(edge, around: hole, width: edgeWidth, inset: -edgeWidth / 2, color: Tokens.Color.captureEdge)
                stroke(outline, around: hole, width: hairline, inset: -edgeWidth - hairline / 2, color: Tokens.Color.captureEdgeOutline)
            }
            if showsSize { placeLabel(SizeLabel.text(for: rect.size), beside: hole.intersection(bounds)) }
        }
    }

    private func placeHandles(around rect: CGRect) {
        let size = Tokens.Capture.handleSize, hairline = 1 / display.scale
        let squares = CGMutablePath(), outlines = CGMutablePath()
        for (_, point) in SelectionHandle.handles(of: rect) {
            let local = CGPoint(x: point.x - display.frame.minX, y: point.y - display.frame.minY)
            // Whole on the display, also at its edge.
            let x = min(max(local.x - size / 2, 0), bounds.maxX - size), y = min(max(local.y - size / 2, 0), bounds.maxY - size)
            let square = CGRect(x: x, y: y, width: size, height: size)
            squares.addRect(square)
            outlines.addRect(square.insetBy(dx: -hairline / 2, dy: -hairline / 2))
        }
        handles.path = squares
        handlesOutline.path = outlines
    }

    /// Where the selection reaches the edge of the display, its own edge stays in sight.
    private func stroke(_ layer: CAShapeLayer, around rect: CGRect, width: CGFloat, inset: CGFloat, color: NSColor) {
        layer.lineWidth = width
        layer.strokeColor = color.cgColor
        layer.path = CGPath(rect: rect.insetBy(dx: inset, dy: inset).intersection(bounds.insetBy(dx: width / 2, dy: width / 2)), transform: nil)
    }

    private func placeLabel(_ text: String, beside selection: CGRect) {
        let font = Tokens.Typeface.measure
        let width = ceil((text as NSString).size(withAttributes: [.font: font]).width) + 2 * Tokens.Space.sm
        label.frame = SizeLabel.frame(for: selection, width: width, in: bounds)
        let height = ceil(font.ascender - font.descender)
        labelText.string = text
        labelText.frame = CGRect(x: 0, y: ((SizeLabel.height - height) / 2).rounded(), width: width, height: height)
    }

    // MARK: Pointer and keys

    func updatePointer(at location: CGPoint? = nil) { pointerShape(at: location).set() }

    /// Crosshair for an area, arrow for a window; while adjusting, what a press there would do.
    private func pointerShape(at location: CGPoint?) -> NSCursor {
        switch mode {
        case .area: return .crosshair
        case .window: return .arrow
        case .adjust:
            guard let adjusting else { return .crosshair }
            let local = location ?? convert(window?.mouseLocationOutsideOfEventStream ?? .zero, from: nil)
            let global = CGPoint(x: local.x + display.frame.minX, y: local.y + display.frame.minY)
            let rect = adjusting.offsetBy(dx: display.frame.minX, dy: display.frame.minY)
            if let handle = SelectionHandle.handle(at: global, of: rect) { return .frameResize(position: handle.position, directions: .all) }
            if isGrabbing { return .closedHand }
            return adjusting.contains(local) ? .openHand : .crosshair
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.activeAlways, .mouseMoved, .mouseEnteredAndExited, .cursorUpdate], owner: self))
    }

    override func cursorUpdate(with event: NSEvent) { updatePointer() }
    override func resetCursorRects() {
        // While adjusting, the pointer depends on where it is and is set as it moves.
        guard mode != .adjust else { return }
        addCursorRect(bounds, cursor: pointerShape(at: nil))
    }
    override func mouseEntered(with event: NSEvent) { updatePointer() }

    private func point(of event: NSEvent) -> CGPoint {
        let local = convert(event.locationInWindow, from: nil)
        return CGPoint(x: display.frame.minX + local.x, y: display.frame.minY + local.y)
    }

    override func mouseDown(with event: NSEvent) {
        let point = point(of: event)
        if event.clickCount == 2 {
            onDoubleClick?(point)
            return
        }
        if mode == .adjust, let adjusting, adjusting.contains(convert(event.locationInWindow, from: nil)) { isGrabbing = true }
        onPointerDown?(point)
        if mode == .adjust { updatePointer(at: convert(event.locationInWindow, from: nil)) }
    }
    override func mouseDragged(with event: NSEvent) { onPointerMoved?(point(of: event)) }
    override func mouseMoved(with event: NSEvent) {
        onPointerMoved?(point(of: event))
        if mode == .adjust { updatePointer(at: convert(event.locationInWindow, from: nil)) }
    }
    override func mouseUp(with event: NSEvent) {
        isGrabbing = false
        onPointerUp?(point(of: event))
        if mode == .adjust { updatePointer(at: convert(event.locationInWindow, from: nil)) }
    }
    override func rightMouseDown(with event: NSEvent) { onBack?() }

    override func keyDown(with event: NSEvent) {
        // Everything else is swallowed: typed text must not land in an app that stands still.
        let flags = event.modifierFlags
        let large = flags.contains(.shift), edge = flags.contains(.option)
        switch event.keyCode {
        // Arrows repeat while held, as they do everywhere.
        case 123: onArrow?(ArrowKey(dx: -1, dy: 0, large: large, edge: edge))
        case 124: onArrow?(ArrowKey(dx: 1, dy: 0, large: large, edge: edge))
        case 125: onArrow?(ArrowKey(dx: 0, dy: 1, large: large, edge: edge))
        case 126: onArrow?(ArrowKey(dx: 0, dy: -1, large: large, edge: edge))
        case _ where event.isARepeat: break
        case 36, 76: onConfirm?()
        case 49: onSpace?()
        case 53: onBack?()
        default: break
        }
    }

    override func keyUp(with event: NSEvent) {
        if event.keyCode == 49 { onSpaceUp?() }
    }

    override func flagsChanged(with event: NSEvent) {
        onModifiers?(event.modifierFlags.contains(.shift), event.modifierFlags.contains(.option))
    }

    /// Before the menu of AraUtils sees them, which has ⌘Q.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.type == .keyDown { keyDown(with: event) }
        return true
    }
}

private extension SelectionHandle {
    var position: NSCursor.FrameResizePosition {
        switch self {
        case .topLeft: .topLeft
        case .top: .top
        case .topRight: .topRight
        case .right: .right
        case .bottomRight: .bottomRight
        case .bottom: .bottom
        case .bottomLeft: .bottomLeft
        case .left: .left
        }
    }
}
