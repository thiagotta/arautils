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
    var onSpace: (() -> Void)?
    var onBack: (() -> Void)?

    private let root = CALayer()
    private let picture = CALayer()
    private let dimming = CAShapeLayer()
    private let tint = CALayer()
    private let outline = CAShapeLayer()
    private let edge = CAShapeLayer()
    private let label = CALayer()
    private let labelText = CATextLayer()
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
        super.init(frame: NSRect(origin: .zero, size: display.frame.size))
        root.isGeometryFlipped = true
        layer = root
        wantsLayer = true
        for layer in [picture, dimming, tint, outline, edge, label] {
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

    static let instructions = "Capture area. Drag to select, Space to choose a window, Escape to cancel."

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    func show(_ image: CGImage) {
        withoutAnimation {
            picture.contents = image
            picture.isHidden = false
            dimming.isHidden = false
            highlight(nil)
        }
    }

    /// Frees the picture, which is many megabytes.
    func clear() { withoutAnimation { picture.contents = nil } }

    // MARK: What is chosen

    func highlight(_ highlight: CaptureHighlight?) {
        withoutAnimation {
            let whole = CGMutablePath(rect: bounds, transform: nil)
            var isWindow = false, showsSize = false, rect: CGRect?
            switch highlight {
            case .area(let area, let id) where id == display.id: (rect, showsSize) = (area, true)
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
            guard let hole, let rect else { return }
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

    func updatePointer() { (mode == .area ? NSCursor.crosshair : .arrow).set() }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.activeAlways, .mouseMoved, .mouseEnteredAndExited, .cursorUpdate], owner: self))
    }

    override func cursorUpdate(with event: NSEvent) { updatePointer() }
    override func resetCursorRects() { addCursorRect(bounds, cursor: mode == .area ? .crosshair : .arrow) }
    override func mouseEntered(with event: NSEvent) { updatePointer() }

    private func point(of event: NSEvent) -> CGPoint {
        let local = convert(event.locationInWindow, from: nil)
        return CGPoint(x: display.frame.minX + local.x, y: display.frame.minY + local.y)
    }

    override func mouseDown(with event: NSEvent) { onPointerDown?(point(of: event)) }
    override func mouseDragged(with event: NSEvent) { onPointerMoved?(point(of: event)) }
    override func mouseMoved(with event: NSEvent) { onPointerMoved?(point(of: event)) }
    override func mouseUp(with event: NSEvent) { onPointerUp?(point(of: event)) }
    override func rightMouseDown(with event: NSEvent) { onBack?() }

    override func keyDown(with event: NSEvent) {
        // Everything else is swallowed: typed text must not land in an app that stands still.
        guard !event.isARepeat else { return }
        switch event.keyCode {
        case 49: onSpace?()
        case 53: onBack?()
        default: break
        }
    }

    /// Before the menu of AraUtils sees them, which has ⌘Q.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.type == .keyDown { keyDown(with: event) }
        return true
    }
}
