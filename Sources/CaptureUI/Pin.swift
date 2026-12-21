import AppKit
import AraCore
import AraDesign
import CaptureCore

/// Global points from the top left, as the core counts them, and AppKit's from the bottom left.
@MainActor
enum ScreenSpace {
    static var height: CGFloat { NSScreen.screens.first?.frame.maxY ?? 0 }
    static func appKit(_ rect: CGRect) -> NSRect { NSRect(x: rect.minX, y: height - rect.maxY, width: rect.width, height: rect.height) }
    static func topLeft(_ rect: NSRect) -> CGRect { CGRect(x: rect.minX, y: height - rect.maxY, width: rect.width, height: rect.height) }
    static func topLeft(_ point: NSPoint) -> CGPoint { CGPoint(x: point.x, y: height - point.y) }

    static func screen(_ id: UInt32) -> NSScreen? {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        return NSScreen.screens.first { ($0.deviceDescription[key] as? NSNumber)?.uint32Value == id }
    }
}

/// Keeps captures above other windows until they are closed.
@MainActor
public final class PinController: CapturePinning {
    /// Copies a capture; the app writes it to the clipboard.
    public var onCopy: (Data) -> Void = { _ in }
    /// Opens a pinned capture in the editor.
    public var onEdit: (PinRequest) -> Void = { _ in }
    /// The number of pins changed.
    public var onCountChanged: (Int) -> Void = { _ in }
    /// Lets the pointer change while AraUtils is not the active app.
    public var allowPointer: () -> Void = {}

    private var panels: [PinPanel] = []

    public init() {}

    public var count: Int { panels.count }

    public func pin(_ request: PinRequest) {
        let screen = ScreenSpace.screen(request.display.id) ?? NSScreen.main ?? NSScreen.screens.first
        let visible = ScreenSpace.topLeft(screen?.visibleFrame ?? .zero)
        let size = CGSize(width: CGFloat(request.picture.image.width) / request.picture.scale, height: CGFloat(request.picture.image.height) / request.picture.scale)
        // A capture from a display that is gone has no place on the screens there are.
        let captured = ScreenSpace.screen(request.display.id) == nil ? nil : request.frame
        let frame = PinPlacement.frame(captured: captured, size: size, visible: visible, existing: panels.map { ScreenSpace.topLeft($0.frame) })
        let panel = PinPanel(request, size: size, frame: ScreenSpace.appKit(frame))
        panel.pinView.onClose = { [weak self, weak panel] in panel.map { self?.close($0) } }
        panel.pinView.onCopy = { [weak self] in self?.onCopy(request.png) }
        panel.pinView.onCloseAll = { [weak self] in self?.closeAll() }
        panel.pinView.onEdit = { [weak self] in self?.onEdit(request) }
        panel.pinView.others = { [weak self] in (self?.panels.count ?? 1) - 1 }
        panel.pinView.setPointer = { [weak self] in
            self?.allowPointer()
            $0.set()
        }
        panels.append(panel)
        panel.orderFrontRegardless()
        Log.capture.info("Pinned a capture of \(Int(size.width)) × \(Int(size.height)) points")
        onCountChanged(panels.count)
    }

    public func closeAll() {
        panels.forEach { $0.orderOut(nil) }
        panels = []
        onCountChanged(0)
    }

    private func close(_ panel: PinPanel) {
        panel.orderOut(nil)
        panels.removeAll { $0 === panel }
        onCountChanged(panels.count)
    }

    /// For live checks: the pins' frames in AppKit's coordinates, oldest first.
    public var frames: [CGRect] { panels.map(\.frame) }
    /// For live checks: the close button of a pin, in AppKit's coordinates.
    public func closeButton(of index: Int) -> CGRect? {
        guard panels.indices.contains(index) else { return nil }
        let panel = panels[index], button = panel.pinView.closeButton
        return panel.convertToScreen(button.convert(button.bounds, to: nil))
    }
    /// For live checks: whether the close button shows.
    public func showsClose(_ index: Int) -> Bool { panels.indices.contains(index) && !panels[index].pinView.closeButton.isHidden }
    /// For live checks: whether a pin has the keyboard.
    public func isKey(_ index: Int) -> Bool { panels.indices.contains(index) && panels[index].isKeyWindow }
}

/// Takes the keyboard when clicked, without making AraUtils the active app.
final class PinPanel: NSPanel {
    let pinView: PinView

    init(_ request: PinRequest, size: CGSize, frame: NSRect) {
        pinView = PinView(request.picture, size: size)
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        canHide = false
        animationBehavior = .none
        isReleasedWhenClosed = false
        acceptsMouseMovedEvents = true
        contentView = pinView
        initialFirstResponder = pinView
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// Window › Close, while AraUtils is the active app and its menu takes ⌘W first.
    override func performClose(_ sender: Any?) { pinView.onClose() }

    /// Escape, however it arrives.
    override func cancelOperation(_ sender: Any?) { pinView.onClose() }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { return pinView.onClose() }
        super.keyDown(with: event)
    }
}

/// The picture, a close button under the pointer, and the hand that moves it.
final class PinView: NSView {
    static let closeSize: CGFloat = 20
    static let closeInset: CGFloat = 6

    var onClose: () -> Void = {}
    var onCopy: () -> Void = {}
    var onCloseAll: () -> Void = {}
    var onEdit: () -> Void = {}
    /// How many other pins there are.
    var others: () -> Int = { 0 }
    var setPointer: (NSCursor) -> Void = { $0.set() }

    let closeButton: PinCloseButton
    private let image: CGImage
    /// Its size in points at 100 %.
    let size: CGSize
    private var grab: NSPoint?

    init(_ picture: CapturedPicture, size: CGSize) {
        image = picture.image
        self.size = size
        closeButton = PinCloseButton()
        super.init(frame: NSRect(origin: .zero, size: size))
        wantsLayer = true
        autoresizingMask = [.width, .height]
        closeButton.isHidden = true
        closeButton.onClick = { [weak self] in self?.onClose() }
        addSubview(closeButton)
        layoutClose()
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("Pinned capture, \(Int(size.width)) by \(Int(size.height))")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resizeSubviews(withOldSize oldSize: NSSize) {
        super.resizeSubviews(withOldSize: oldSize)
        layoutClose()
    }

    private func layoutClose() {
        closeButton.frame = NSRect(x: Self.closeInset, y: Self.closeInset, width: Self.closeSize, height: Self.closeSize)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let actual = abs(bounds.width - size.width) < 0.5 && abs(bounds.height - size.height) < 0.5
        context.interpolationQuality = actual ? .none : .high
        context.saveGState()
        // The view is flipped; pictures are drawn from the bottom.
        context.translateBy(x: 0, y: bounds.height)
        context.scaleBy(x: 1, y: -1)
        context.draw(image, in: bounds)
        context.restoreGState()
        let line = 1 / max(1, window?.backingScaleFactor ?? 2)
        Tokens.Color.thumbnailOutline.setStroke()
        let outline = NSBezierPath(rect: bounds.insetBy(dx: line / 2, dy: line / 2))
        outline.lineWidth = line
        outline.stroke()
    }

    // MARK: Pointer

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect], owner: self))
    }

    func hover(_ on: Bool) { closeButton.isHidden = !on }

    override func mouseEntered(with event: NSEvent) { hover(true) }

    override func mouseExited(with event: NSEvent) {
        guard grab == nil else { return }
        hover(false)
        setPointer(.arrow)
    }

    override func mouseMoved(with event: NSEvent) {
        hover(true)
        let point = convert(event.locationInWindow, from: nil)
        setPointer(closeButton.frame.contains(point) ? .arrow : .openHand)
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeKey()
        window?.makeFirstResponder(self)
        if event.clickCount == 2 { return actualSize() }
        grab = NSEvent.mouseLocation
        setPointer(.closedHand)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let grab, let window else { return }
        let now = NSEvent.mouseLocation
        window.setFrameOrigin(NSPoint(x: window.frame.minX + now.x - grab.x, y: window.frame.minY + now.y - grab.y))
        self.grab = now
    }

    override func mouseUp(with event: NSEvent) {
        grab = nil
        setPointer(.openHand)
    }

    // MARK: Size

    override func scrollWheel(with event: NSEvent) {
        let delta = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY : event.scrollingDeltaY * 8
        guard delta != 0 else { return }
        resize(by: pow(1.01, delta), around: NSEvent.mouseLocation)
    }

    override func magnify(with event: NSEvent) {
        resize(by: 1 + event.magnification, around: NSEvent.mouseLocation)
    }

    func resize(by factor: CGFloat, around point: NSPoint) {
        guard let window, let visible = (window.screen ?? NSScreen.main)?.visibleFrame else { return }
        let frame = PinPlacement.resized(
            ScreenSpace.topLeft(window.frame), by: factor, around: ScreenSpace.topLeft(point), size: size, visible: ScreenSpace.topLeft(visible)
        )
        window.setFrame(ScreenSpace.appKit(frame), display: true)
    }

    func actualSize() {
        guard let window, let visible = (window.screen ?? NSScreen.main)?.visibleFrame else { return }
        let frame = PinPlacement.actualSize(ScreenSpace.topLeft(window.frame), size: size, visible: ScreenSpace.topLeft(visible))
        window.setFrame(ScreenSpace.appKit(frame), display: true)
    }

    // MARK: Keys and menu

    override func keyDown(with event: NSEvent) {
        // Escape; other keys go nowhere.
        if event.keyCode == 53 { onClose() }
    }

    override func cancelOperation(_ sender: Any?) { onClose() }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command else { return false }
        switch event.charactersIgnoringModifiers {
        case "w": onClose()
        case "c": onCopy()
        case "0": actualSize()
        default: return false
        }
        return true
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = NSMenu()
        func add(_ title: String, _ action: Selector) {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            menu.addItem(item)
        }
        add("Edit", #selector(editCapture))
        add("Copy", #selector(copyCapture))
        add("Actual Size", #selector(actualSizeFromMenu))
        menu.addItem(.separator())
        add("Close", #selector(closeFromMenu))
        if others() > 0 { add("Close All Pins", #selector(closeAllFromMenu)) }
        return menu
    }

    @objc private func editCapture() { onEdit() }
    @objc private func copyCapture() { onCopy() }

    @objc private func actualSizeFromMenu() { actualSize() }
    @objc private func closeFromMenu() { onClose() }
    @objc private func closeAllFromMenu() { onCloseAll() }
}

/// A dark circle with a cross, like a close button over a picture.
final class PinCloseButton: NSView {
    var onClick: () -> Void = {}

    override init(frame: NSRect) {
        super.init(frame: frame)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel("Close")
        toolTip = "Close"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) { onClick() }
    }
    override func accessibilityPerformPress() -> Bool {
        onClick()
        return true
    }

    override func draw(_ dirtyRect: NSRect) {
        Tokens.Color.badgeFill.setFill()
        NSBezierPath(ovalIn: bounds).fill()
        Tokens.Color.badgeOutline.setStroke()
        let ring = NSBezierPath(ovalIn: bounds.insetBy(dx: 0.5, dy: 0.5))
        ring.lineWidth = 1
        ring.stroke()
        let symbol = NSImage(systemSymbolName: "xmark", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 9, weight: .bold).applying(.init(paletteColors: [.white])))
        guard let symbol else { return }
        let size = symbol.size
        symbol.draw(in: NSRect(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2, width: size.width, height: size.height))
    }
}

extension CaptureFixtures {
    /// A pin of a made-up capture, with the pointer on it or not.
    public static func pin(size: CGSize, hovered: Bool) -> NSView? {
        guard let screen = screen(dark: false) else { return nil }
        guard let cut = screen.cropping(to: CGRect(x: 220, y: 260, width: size.width * 2, height: size.height * 2)) else { return nil }
        let view = PinView(CapturedPicture(image: cut, scale: 2), size: size)
        view.hover(hovered)
        return view
    }
}
