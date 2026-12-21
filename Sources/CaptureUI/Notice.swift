import AppKit
import AraDesign
import CaptureCore
import UniformTypeIdentifiers

/// What the corner shows: the capture and one line, or what went wrong. With a thumbnail, the
/// pointer on it replaces the line by buttons, and the picture can be dragged out.
final class NoticeView: NSView {
    static let problemWidth: CGFloat = 280
    static let widestLine: CGFloat = 280
    static let button = CGSize(width: 24, height: 20)

    var onAction: ((ThumbnailAction) -> Void)?
    var onDropped: (() -> Void)?
    var onDragging: ((Bool) -> Void)?
    var onEdit: (() -> Void)?
    var onHover: ((Bool) -> Void)?
    var setPointer: ((NSCursor) -> Void)?

    private let line: NSTextField
    private var row: NSView?
    private var preview: PreviewView?
    private(set) var isHovered = false

    init(_ notice: CaptureNotice, preview: CapturedPicture?, thumbnail: Thumbnail? = nil, style: HUDBackgroundView.Style? = nil) {
        line = NSTextField(wrappingLabelWithString: notice.text)
        super.init(frame: .zero)
        let background = HUDBackgroundView(style: style, cornerRadius: Tokens.Radius.tile)
        let padding = Tokens.Space.sm
        line.font = Tokens.Typeface.tileTitle
        line.textColor = .labelColor
        line.isSelectable = false
        var size: CGSize
        if notice.isProblem {
            let symbol = NSImageView()
            symbol.image = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: "Problem")?
                .withSymbolConfiguration(.init(pointSize: 14, weight: .regular))
            symbol.contentTintColor = .systemRed
            let side: CGFloat = 20
            let width = Self.problemWidth - 2 * padding - side - padding
            let height = ceil(line.sizeThatFits(NSSize(width: width, height: .greatestFiniteMagnitude)).height)
            size = CGSize(width: Self.problemWidth, height: max(height, side) + 2 * padding)
            symbol.frame = NSRect(x: padding, y: (size.height - side) / 2, width: side, height: side)
            line.frame = NSRect(x: 2 * padding + side, y: (size.height - height) / 2, width: width, height: height)
            background.contentView.addSubview(symbol)
        } else {
            line.maximumNumberOfLines = 1
            line.lineBreakMode = .byTruncatingMiddle
            line.alignment = .center
            let natural = line.sizeThatFits(NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude))
            let text = CGSize(width: min(ceil(natural.width), Self.widestLine), height: max(ceil(natural.height), Self.button.height))
            let picture = preview.map {
                CGSize(width: CGFloat($0.image.width) / $0.scale, height: CGFloat($0.image.height) / $0.scale)
            }
            let actions = thumbnail?.actions ?? []
            // Never narrower than the buttons, so that the pointer changes nothing but the line.
            let rowWidth = actions.isEmpty ? 0 : CGFloat(actions.count) * Self.button.width + CGFloat(actions.count) * Tokens.Space.xs
            let width = max(text.width, picture?.width ?? 0, rowWidth)
            size = CGSize(width: width + 2 * padding, height: text.height + 2 * padding)
            line.frame = NSRect(x: padding, y: padding + (text.height - ceil(natural.height)) / 2, width: width, height: ceil(natural.height))
            if !actions.isEmpty {
                let row = Self.buttons(actions, width: width) { [weak self] in self?.onAction?($0) }
                row.frame = NSRect(x: padding, y: padding + (text.height - Self.button.height) / 2, width: width, height: Self.button.height)
                row.isHidden = true
                background.contentView.addSubview(row)
                self.row = row
            }
            if let preview, let picture {
                let view = PreviewView(preview.image, thumbnail: thumbnail)
                view.frame = NSRect(
                    x: (padding + (width - picture.width) / 2).rounded(), y: padding + text.height + Tokens.Space.xs,
                    width: picture.width, height: picture.height
                )
                view.onDropped = { [weak self] in self?.onDropped?() }
                view.onDragging = { [weak self] in self?.onDragging?($0) }
                view.onClick = { [weak self] in self?.onEdit?() }
                background.contentView.addSubview(view)
                self.preview = view
                size.height = view.frame.maxY + padding
            }
        }
        background.contentView.addSubview(line)
        frame = NSRect(origin: .zero, size: size)
        background.frame = bounds
        addSubview(background)
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel(thumbnail == nil ? notice.text : "Capture, \(notice.text)")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Buttons in place of the line, or the line again.
    func hover(_ on: Bool) {
        guard let row, on != isHovered else { return }
        isHovered = on
        row.isHidden = !on
        line.isHidden = on
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        guard row != nil else { return }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect], owner: self))
    }

    override func mouseEntered(with event: NSEvent) {
        hover(true)
        onHover?(true)
    }

    override func mouseExited(with event: NSEvent) {
        hover(false)
        onHover?(false)
        setPointer?(.arrow)
    }

    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let overPicture = preview.map { $0.frame.contains(convert(point, to: $0.superview)) } ?? false
        setPointer?(overPicture ? .openHand : .arrow)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// The button for an action, or the picture for nil.
    func part(_ action: ThumbnailAction?) -> NSView? {
        guard let action else { return preview }
        return row?.subviews.first { ($0 as? NSButton)?.accessibilityLabel() == action.title }
    }

    private static func buttons(_ actions: [ThumbnailAction], width: CGFloat, act: @escaping (ThumbnailAction) -> Void) -> NSView {
        let row = NSView()
        var x: CGFloat = 0
        for action in actions {
            let button = ThumbnailButton(action, act: act)
            // Close stands apart, at the right end.
            let left = action == .close ? width - Self.button.width : x
            button.frame = NSRect(x: left, y: 0, width: Self.button.width, height: Self.button.height)
            row.addSubview(button)
            x += Self.button.width + Tokens.Space.xs
        }
        return row
    }
}

extension ThumbnailAction {
    var symbol: String {
        switch self {
        case .copy: "doc.on.doc"
        case .save: "square.and.arrow.down"
        case .showInFinder: "folder"
        case .pin: "pin"
        case .delete: "trash"
        case .close: "xmark"
        }
    }
}

/// A symbol that clicks without activating AraUtils, with a quiet fill under the pointer.
private final class ThumbnailButton: NSButton {
    private let act: () -> Void
    private var isUnderPointer = false { didSet { needsDisplay = true } }

    init(_ action: ThumbnailAction, act: @escaping (ThumbnailAction) -> Void) {
        self.act = { act(action) }
        super.init(frame: .zero)
        isBordered = false
        imagePosition = .imageOnly
        image = NSImage(systemSymbolName: action.symbol, accessibilityDescription: action.title)?
            .withSymbolConfiguration(.init(pointSize: 13, weight: .regular))
        contentTintColor = .secondaryLabelColor
        toolTip = action.title
        setAccessibilityLabel(action.title)
        target = self
        self.action = #selector(clicked)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    @objc private func clicked() { act() }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    override func mouseEntered(with event: NSEvent) {
        isUnderPointer = true
        contentTintColor = .labelColor
    }

    override func mouseExited(with event: NSEvent) {
        isUnderPointer = false
        contentTintColor = .secondaryLabelColor
    }

    override func draw(_ dirtyRect: NSRect) {
        if isUnderPointer {
            Tokens.Color.selectionFill.setFill()
            NSBezierPath(roundedRect: bounds, xRadius: Tokens.Radius.thumb, yRadius: Tokens.Radius.thumb).fill()
        }
        super.draw(dirtyRect)
    }
}

private final class PreviewView: NSView, NSDraggingSource {
    private let image: CGImage
    private let thumbnail: Thumbnail?
    var onDropped: (() -> Void)?
    var onDragging: ((Bool) -> Void)?
    /// Pressed and let go without dragging.
    var onClick: (() -> Void)?
    private var dragged = false

    init(_ image: CGImage, thumbnail: Thumbnail?) {
        self.image = image
        self.thumbnail = thumbnail
        super.init(frame: .zero)
        wantsLayer = true
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func draw(_ dirtyRect: NSRect) {
        // Tiny pictures have no room for round corners.
        let radius = min(Tokens.Radius.thumb, bounds.width / 4, bounds.height / 4)
        let path = NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius)
        NSGraphicsContext.saveGraphicsState()
        path.addClip()
        NSGraphicsContext.current?.cgContext.draw(image, in: bounds)
        // Half of the line lies outside and is cut off.
        path.lineWidth = 2 / max(1, window?.backingScaleFactor ?? 2)
        Tokens.Color.thumbnailOutline.setStroke()
        path.stroke()
        NSGraphicsContext.restoreGraphicsState()
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { thumbnail != nil }

    override func mouseDown(with event: NSEvent) { dragged = false }

    override func mouseUp(with event: NSEvent) {
        if !dragged, thumbnail != nil, bounds.contains(convert(event.locationInWindow, from: nil)) { onClick?() }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let thumbnail, !dragged else { return }
        dragged = true
        let writer: NSPasteboardWriting = thumbnail.path.map { NSURL(fileURLWithPath: $0) } ?? CapturePromise(thumbnail)
        let item = NSDraggingItem(pasteboardWriter: writer)
        item.setDraggingFrame(bounds, contents: NSImage(cgImage: image, size: bounds.size))
        onDragging?(true)
        beginDraggingSession(with: [item], event: event, source: self)
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        .copy
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        onDragging?(false)
        if operation != [] { onDropped?() }
    }
}

/// A PNG file written only where it is dropped, and the picture for apps that take only pictures.
/// Its own delegate: it lives as long as the drop needs it, the corner may not.
/// macOS calls the delegate on threads of its own.
final class CapturePromise: NSFilePromiseProvider, NSFilePromiseProviderDelegate {
    private nonisolated let png: Data
    private nonisolated let name: String
    private nonisolated let queue = OperationQueue()

    init(_ thumbnail: Thumbnail) {
        png = thumbnail.png
        name = thumbnail.fileName
        super.init()
        fileType = UTType.png.identifier
        delegate = self
    }

    nonisolated override func writableTypes(for pasteboard: NSPasteboard) -> [NSPasteboard.PasteboardType] {
        super.writableTypes(for: pasteboard) + [.png]
    }

    nonisolated override func pasteboardPropertyList(forType type: NSPasteboard.PasteboardType) -> Any? {
        type == .png ? png : super.pasteboardPropertyList(forType: type)
    }

    nonisolated func filePromiseProvider(_ provider: NSFilePromiseProvider, fileNameForType fileType: String) -> String { name }

    nonisolated func filePromiseProvider(_ provider: NSFilePromiseProvider, writePromiseTo url: URL, completionHandler: @escaping (Error?) -> Void) {
        do {
            try png.write(to: url, options: .withoutOverwriting)
            completionHandler(nil)
        } catch {
            completionHandler(error)
        }
    }

    nonisolated func operationQueue(for provider: NSFilePromiseProvider) -> OperationQueue { queue }
}

/// A panel that takes clicks but never the keyboard.
private final class CornerPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Shows the picture of a capture, or a problem, in the lower right corner for a while.
@MainActor
public final class CaptureNoticeController: CaptureNoticePresenting {
    private var panel: NSPanel?
    private var timer: Timer?

    public var onAction: ((ThumbnailAction) -> Void)?
    public var onDropped: (() -> Void)?
    /// The picture was clicked.
    public var onEdit: (() -> Void)?
    /// A drag of the picture began (true) or ended. AraUtils' own shortcuts need help meanwhile.
    public var onDragging: (Bool) -> Void = { _ in }
    /// The picture went by itself, after its time.
    public var onGone: (() -> Void)?
    /// Lets the pointer change while AraUtils is not the active app.
    public var allowPointer: () -> Void = {}

    public init() {}

    public func show(_ notice: CaptureNotice, preview: CapturedPicture?, on display: DisplaySnapshot?, thumbnail: Thumbnail?) {
        _ = dismiss()
        let view = NoticeView(notice, preview: preview, thumbnail: thumbnail)
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        let screen = NSScreen.screens.first { ($0.deviceDescription[key] as? NSNumber)?.uint32Value == display?.id } ?? NSScreen.main ?? NSScreen.screens.first
        let visible = screen?.visibleFrame ?? .zero
        let panel = CornerPanel(
            contentRect: NSRect(
                x: visible.maxX - view.frame.width - Tokens.Space.lg, y: visible.minY + Tokens.Space.lg,
                width: view.frame.width, height: view.frame.height
            ), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.canHide = false
        panel.animationBehavior = .none
        panel.isReleasedWhenClosed = false
        panel.ignoresMouseEvents = thumbnail == nil
        panel.acceptsMouseMovedEvents = thumbnail != nil
        panel.contentView = view
        view.onAction = { [weak self] in self?.onAction?($0) }
        view.onDropped = { [weak self] in self?.onDropped?() }
        view.onEdit = { [weak self] in self?.onEdit?() }
        view.onDragging = { [weak self] dragging in
            guard let self else { return }
            // It stays while dragged, and after a cancelled drag as after the pointer left.
            if dragging { self.timer?.invalidate(); self.timer = nil } else { self.wait(Tokens.Motion.afterHover) }
            self.onDragging(dragging)
        }
        view.onHover = { [weak self] in self?.hovered($0) }
        view.setPointer = { [weak self] in
            self?.allowPointer()
            $0.set()
        }
        panel.orderFrontRegardless()
        self.panel = panel
        announce(notice.text, from: NSApp as Any)
        let underPointer = thumbnail != nil && panel.frame.contains(NSEvent.mouseLocation)
        if underPointer {
            // Shown again after a button: the pointer is already on it.
            view.hover(true)
        } else {
            wait(notice.isProblem ? Tokens.Motion.problem : Tokens.Motion.thumbnail)
        }
    }

    private func hovered(_ on: Bool) {
        timer?.invalidate()
        timer = nil
        if !on { wait(Tokens.Motion.afterHover) }
    }

    private func wait(_ seconds: TimeInterval) {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.dismiss() else { return }
                self.onGone?()
            }
        }
    }

    public func dismiss() -> Bool {
        timer?.invalidate()
        timer = nil
        guard let panel else { return false }
        panel.orderOut(nil)
        self.panel = nil
        return true
    }

    /// For live checks.
    public var frame: CGRect? { panel?.frame }
    /// For live checks: whether the buttons are showing.
    public var showsButtons: Bool { (panel?.contentView as? NoticeView)?.isHovered ?? false }
    /// For live checks: whether it waits to go.
    public var isWaiting: Bool { timer != nil }
    /// For live checks: where a button or the picture is, in screen coordinates.
    public func frame(of action: ThumbnailAction?) -> CGRect? {
        guard let panel, let view = panel.contentView as? NoticeView, let part = view.part(action) else { return nil }
        return panel.convertToScreen(part.convert(part.bounds, to: nil))
    }
}

extension CaptureNoticeController {
    /// Hands the buttons, drops and endings to the coordinator.
    public func connect(to coordinator: CaptureCoordinator) {
        onAction = { [weak coordinator] in coordinator?.act($0) }
        onDropped = { [weak coordinator] in coordinator?.dropped() }
        onEdit = { [weak coordinator] in coordinator?.edit() }
        onGone = { [weak coordinator] in coordinator?.gone() }
    }
}
