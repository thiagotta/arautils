import AppKit
import AraCore
import AraDesign
import CaptureCore

/// Opens captures in editor windows, one each, and hands their results to the app.
@MainActor
public final class CaptureEditorController: CaptureEditing {
    /// Copies the edited capture; returns whether it did.
    public var onCopy: (CapturedPicture) async -> Bool = { _ in false }
    /// Saves it as a new file; returns the line for the window, such as "Saved to Screenshots".
    public var onSave: (CapturedPicture) async -> String = { _ in "" }
    public var onPin: (PinRequest) -> Void = { _ in }
    /// Copy and close: the app delivers it as a capture.
    public var onDone: (CapturedPicture, DisplaySnapshot) -> Void = { _, _ in }
    /// Brings a new window forward, for the Dock and the switcher too. Nil brings it forward alone.
    public var onOpen: ((NSWindow) -> Void)?

    private var open: [EditorWindowController] = []

    public init() {}

    public func edit(_ request: PinRequest) {
        let span = PerfSpan("capture.edit")
        let controller = EditorWindowController(request)
        controller.owner = self
        open.append(controller)
        controller.place()
        if let onOpen {
            onOpen(controller.window)
        } else {
            NSApp.activate()
            controller.window.makeKeyAndOrderFront(nil)
        }
        controller.window.makeFirstResponder(controller.canvas)
        span.end()
        Log.capture.info("Editing a capture of \(request.picture.image.width) × \(request.picture.image.height) pixels")
    }

    fileprivate func closed(_ controller: EditorWindowController) { open.removeAll { $0 === controller } }

    /// For live checks: the editors that are open, oldest first.
    public var windows: [NSWindow] { open.map(\.window) }
    /// For live checks: the canvas of an editor, in AppKit's screen coordinates, and the capture's
    /// size in points.
    public func canvas(of index: Int) -> (frame: CGRect, size: CGSize)? {
        guard open.indices.contains(index) else { return nil }
        let controller = open[index], canvas = controller.canvas
        return (controller.window.convertToScreen(canvas.convert(canvas.frameInView, to: nil)), controller.editor.document.crop.size)
    }
    /// For live checks: the marks in an editor.
    public func marks(of index: Int) -> [MarkKind] { open.indices.contains(index) ? open[index].editor.document.marks.map(\.kind) : [] }
    /// For live checks: the tool chosen, and the tool each toolbar button shows.
    public func tools(of index: Int) -> (chosen: EditorTool, shown: [EditorTool])? {
        open.indices.contains(index) ? (open[index].editor.tool, open[index].shownTools) : nil
    }
    /// For live checks: chooses a tool, as its key would.
    public func choose(_ tool: EditorTool, in index: Int) { if open.indices.contains(index) { open[index].choose(tool) } }
    /// For live checks: how long drag steps took to draw, and forgets them.
    public func takeDrawTimes() -> [Double] {
        defer { EditorCanvas.drawTimes = [] }
        return EditorCanvas.drawTimes
    }
    /// For live checks: what Done gives.
    public func done(_ index: Int) { if open.indices.contains(index) { open[index].done() } }
    /// For live checks: whether the closing sheet is up.
    public func isAsking(_ index: Int) -> Bool { open.indices.contains(index) && open[index].window.attachedSheet != nil }
    /// For live checks: answers the sheet.
    public func answer(_ response: NSApplication.ModalResponse, in index: Int) {
        guard open.indices.contains(index), let sheet = open[index].window.attachedSheet else { return }
        open[index].window.endSheet(sheet, returnCode: response)
    }
}

/// One editor: window, toolbar, canvas.
@MainActor
final class EditorWindowController: NSObject, NSWindowDelegate, NSToolbarDelegate {
    /// Wide enough for the whole toolbar.
    static let minimumSize = NSSize(width: 900, height: 360)

    let window: NSWindow
    let canvas: EditorCanvas
    private(set) var editor: Editor
    weak var owner: CaptureEditorController?
    private let request: PinRequest
    private let container = EditorContainer()
    private let tools = NSSegmentedControl()
    /// The tool each button shows: the last chosen of its group.
    private var shown = EditorTool.groups.map { $0[0] }
    var shownTools: [EditorTool] { shown }
    private let colors = NSPopUpButton()
    private let sizes = NSSegmentedControl()
    private let history = NSSegmentedControl()
    private let output = NSSegmentedControl()
    private var closing = false

    init(_ request: PinRequest) {
        self.request = request
        let picture = request.picture
        let size = CGSize(width: CGFloat(picture.image.width) / picture.scale, height: CGFloat(picture.image.height) / picture.scale)
        // Read only when the first cover needs them: copying a whole screen's pixels costs time at opening.
        var pixels: EditorPixels??
        editor = Editor(size: size, measure: EditorRenderer.measure) { rect in
            if pixels == nil { pixels = EditorPixels(picture.image, scale: picture.scale) }
            return pixels??.fill(around: rect) ?? EditorRGBA(0.5, 0.5, 0.5)
        }
        canvas = EditorCanvas(image: picture.image)
        window = NSWindow(contentRect: NSRect(origin: .zero, size: Self.minimumSize), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        super.init()
        window.title = "Edit Capture"
        // The toolbar needs the room; the title still names the window in the switcher and Window menu.
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        window.toolbarStyle = .unified
        window.contentMinSize = Self.minimumSize
        window.delegate = self
        window.collectionBehavior = [.fullScreenPrimary]
        container.canvas = canvas
        container.addSubview(container.shadowView)
        container.addSubview(canvas)
        window.contentView = container
        canvas.controller = self
        let toolbar = NSToolbar(identifier: "EditCapture")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        toolbar.allowsUserCustomization = false
        window.toolbar = toolbar
        refresh()
    }

    /// Sized to the capture, in the middle of the screen it was taken on.
    func place() {
        let screen = ScreenSpace.screen(request.display.id) ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let size = editor.document.size
        // Fitted to most of the screen, never above 100 %; the toolbar is about 52 points.
        let zoom = min(1, visible.width * 0.85 / (size.width + 2 * Tokens.Space.lg), (visible.height * 0.85 - 52) / (size.height + 2 * Tokens.Space.lg))
        let content = NSSize(
            width: max(Self.minimumSize.width, size.width * zoom + 2 * Tokens.Space.lg),
            height: max(Self.minimumSize.height, size.height * zoom + 2 * Tokens.Space.lg)
        )
        window.setContentSize(content)
        let frame = window.frame
        window.setFrameOrigin(NSPoint(x: visible.midX - frame.width / 2, y: visible.midY - frame.height / 2))
    }

    // MARK: Changes

    func update(_ change: (inout Editor) -> Void) {
        let crop = editor.document.crop
        change(&editor)
        if editor.document.crop != crop {
            // Grown for a mark: the picture keeps its place if it can.
            container.keepPlace = editor.document.crop.contains(crop)
            container.needsLayout = true
        }
        refresh()
    }

    func refresh() {
        if let group = EditorTool.groups.firstIndex(where: { $0.contains(editor.tool) }) {
            if shown[group] != editor.tool {
                shown[group] = editor.tool
                showTool(in: group)
            }
            tools.selectedSegment = group
        }
        colors.selectItem(at: EditorColor.allCases.firstIndex(of: editor.color) ?? 0)
        sizes.selectedSegment = editor.size.rawValue
        history.setEnabled(editor.canUndo, forSegment: 0)
        history.setEnabled(editor.canRedo, forSegment: 1)
        canvas.editor = editor
        canvas.needsDisplay = true
        canvas.typing(editor.typing)
        canvas.window?.invalidateCursorRects(for: canvas)
        canvas.setAccessibilityLabel(
            "Capture being edited, \(Int(editor.document.crop.width)) by \(Int(editor.document.crop.height)), \(editor.document.marks.count) mark\(editor.document.marks.count == 1 ? "" : "s")"
        )
    }

    func choose(_ tool: EditorTool) {
        commitTyping()
        update { $0.choose(tool) }
    }

    func commitTyping() {
        guard editor.typing != nil else { return }
        let text = canvas.typedText
        update { $0.finishTyping(text) }
    }

    // MARK: Results

    private var result: CapturedPicture? {
        commitTyping()
        let picture = request.picture
        return EditorRenderer.result(editor.document, image: picture.image, scale: picture.scale).map { CapturedPicture(image: $0, scale: picture.scale) }
    }

    /// Then calls back with whether it copied.
    func copyResult(then: @escaping (Bool) -> Void = { _ in }) {
        guard let result, let owner else { return then(false) }
        let document = editor.document
        Task {
            let copied = await owner.onCopy(result)
            if copied { editor.delivered(document) }
            window.subtitle = copied ? "Copied" : "Could not copy."
            then(copied)
        }
    }

    func save() {
        guard let result, let owner else { return }
        let document = editor.document
        Task {
            let line = await owner.onSave(result)
            if !line.hasPrefix("Could not") { editor.delivered(document) }
            window.subtitle = line
        }
    }

    func pin() {
        guard let result, let owner else { return }
        let crop = editor.document.crop
        let frame = request.frame.map { CGRect(x: $0.minX + crop.minX, y: $0.minY + crop.minY, width: crop.width, height: crop.height) }
        // The pin copies with ⌘C; it gets its PNG from the app.
        owner.onPin(PinRequest(picture: result, png: Data(), frame: frame, display: request.display))
    }

    func done() {
        guard let result, let owner else { return }
        owner.onDone(result, request.display)
        editor.delivered(editor.document)
        close()
    }

    /// Asks first when there are changes not copied or saved.
    func requestClose() {
        commitTyping()
        guard !editor.isUnchanged else { return close() }
        guard window.attachedSheet == nil else { return }
        let alert = NSAlert()
        alert.messageText = "Copy the edited capture before closing?"
        alert.informativeText = "Your changes are lost otherwise."
        alert.addButton(withTitle: "Copy")
        alert.addButton(withTitle: "Don't Copy")
        alert.addButton(withTitle: "Cancel")
        alert.beginSheetModal(for: window) { [weak self] response in
            MainActor.assumeIsolated {
                guard let self else { return }
                switch response {
                case .alertFirstButtonReturn:
                    self.copyResult { if $0 { self.close() } }
                case .alertSecondButtonReturn: self.close()
                default: break
                }
            }
        }
    }

    private func close() {
        closing = true
        window.close()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if closing { return true }
        requestClose()
        return false
    }

    func windowWillClose(_ notification: Notification) {
        owner?.closed(self)
    }

    // MARK: Toolbar

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { toolbarDefaultItemIdentifiers(toolbar) }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.tools, .colors, .sizes, .flexibleSpace, .history, .output, .done]
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier identifier: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        let item = NSToolbarItem(itemIdentifier: identifier)
        switch identifier {
        case .tools:
            tools.segmentCount = EditorTool.groups.count
            tools.trackingMode = .selectOne
            for (index, group) in EditorTool.groups.enumerated() {
                tools.setWidth(32, forSegment: index)
                if group.count > 1 {
                    let menu = NSMenu()
                    for tool in group {
                        let entry = NSMenuItem(title: tool.title, action: #selector(toolPicked(_:)), keyEquivalent: String(tool.key))
                        entry.keyEquivalentModifierMask = []
                        entry.image = NSImage(systemSymbolName: tool.symbol, accessibilityDescription: nil)
                        entry.representedObject = tool.rawValue
                        entry.target = self
                        menu.addItem(entry)
                    }
                    tools.setMenu(menu, forSegment: index)
                    tools.setShowsMenuIndicator(true, forSegment: index)
                }
                showTool(in: index)
            }
            tools.target = self
            tools.action = #selector(toolChosen)
            tools.setAccessibilityLabel("Tool")
            item.view = tools
            item.label = "Tool"
        case .colors:
            colors.removeAllItems()
            for color in EditorColor.allCases {
                colors.addItem(withTitle: color.title)
                colors.lastItem?.image = Self.swatch(color)
            }
            colors.imagePosition = .imageOnly
            colors.target = self
            colors.action = #selector(colorChosen)
            colors.toolTip = "Colour"
            colors.setAccessibilityLabel("Colour")
            item.view = colors
            item.label = "Colour"
        case .sizes:
            sizes.segmentCount = EditorSize.allCases.count
            sizes.trackingMode = .selectOne
            for size in EditorSize.allCases {
                sizes.setImage(Self.line(size), forSegment: size.rawValue)
                sizes.setToolTip(size.title, forSegment: size.rawValue)
                sizes.setWidth(30, forSegment: size.rawValue)
            }
            sizes.target = self
            sizes.action = #selector(sizeChosen)
            sizes.setAccessibilityLabel("Size")
            item.view = sizes
            item.label = "Size"
        case .done:
            let button = NSButton(title: "Done", target: self, action: #selector(doneClicked))
            button.bezelStyle = .push
            button.bezelColor = .controlAccentColor
            button.keyEquivalent = "\r"
            button.keyEquivalentModifierMask = .command
            button.toolTip = "Copy and close (⌘↩)"
            item.view = button
            item.label = "Done"
        case .history:
            Self.momentary(history, [("Undo", "arrow.uturn.backward"), ("Redo", "arrow.uturn.forward")])
            history.target = self
            history.action = #selector(historyClicked)
            history.setAccessibilityLabel("Undo and redo")
            item.view = history
            item.label = "Undo"
        case .output:
            Self.momentary(output, [("Pin", "pin"), ("Save", "square.and.arrow.down"), ("Copy", "doc.on.doc")])
            output.target = self
            output.action = #selector(outputClicked)
            output.setAccessibilityLabel("Pin, save or copy")
            item.view = output
            item.label = "Share"
        default:
            return nil
        }
        refresh()
        return item
    }

    private static func momentary(_ control: NSSegmentedControl, _ buttons: [(String, String)]) {
        control.segmentCount = buttons.count
        control.trackingMode = .momentary
        for (index, (title, symbol)) in buttons.enumerated() {
            control.setImage(NSImage(systemSymbolName: symbol, accessibilityDescription: title), forSegment: index)
            control.setToolTip(title, forSegment: index)
            control.setWidth(32, forSegment: index)
        }
    }

    @objc private func historyClicked() {
        commitTyping()
        if history.selectedSegment == 0 { update { $0.undo() } } else { update { $0.redo() } }
    }

    @objc private func outputClicked() {
        switch output.selectedSegment {
        case 0: pin()
        case 1: save()
        default: copyResult()
        }
    }

    @objc private func toolChosen() { choose(shown[max(0, tools.selectedSegment)]) }
    @objc private func toolPicked(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let tool = EditorTool(rawValue: raw) else { return }
        choose(tool)
    }

    /// A button's picture and help for the tool it shows; a shared button names the other tool too.
    private func showTool(in group: Int) {
        let tool = shown[group]
        let others = EditorTool.groups[group].filter { $0 != tool }
        let description = others.isEmpty ? tool.title : "\(tool.title), with \(others.map(\.title).joined(separator: ", ")) in its menu"
        tools.setImage(NSImage(systemSymbolName: tool.symbol, accessibilityDescription: description), forSegment: group)
        tools.setToolTip(([tool.help] + others.map { "hold for \($0.help)" }).joined(separator: " — "), forSegment: group)
    }
    @objc private func colorChosen() { update { $0.choose(EditorColor.allCases[max(0, colors.indexOfSelectedItem)]) } }
    @objc private func sizeChosen() { update { $0.choose(EditorSize.allCases[max(0, sizes.selectedSegment)]) } }
    @objc private func doneClicked() { done() }

    private static func swatch(_ color: EditorColor) -> NSImage {
        NSImage(size: NSSize(width: 14, height: 14), flipped: false) { rect in
            EditorRenderer.ns(color.rgba).setFill()
            let circle = NSBezierPath(ovalIn: rect.insetBy(dx: 1, dy: 1))
            circle.fill()
            NSColor.separatorColor.setStroke()
            circle.lineWidth = 1
            circle.stroke()
            return true
        }
    }

    private static func line(_ size: EditorSize) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 14), flipped: false) { rect in
            NSColor.black.setFill()
            let height = [1.5, 3, 5][size.rawValue]
            NSBezierPath(roundedRect: NSRect(x: 1, y: rect.midY - height / 2, width: 16, height: height), xRadius: height / 2, yRadius: height / 2).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = size.title
        return image
    }
}

extension NSToolbarItem.Identifier {
    static let tools = Self("tools"), colors = Self("colors"), sizes = Self("sizes")
    static let history = Self("history"), output = Self("output"), done = Self("done")
}

extension EditorTool {
    /// The toolbar's buttons: variants share one.
    static let groups: [[EditorTool]] = [[.select], [.crop], [.pen, .highlighter], [.arrow], [.box, .oval], [.text], [.step], [.spotlight], [.cover, .pixelate]]

    var symbol: String {
        switch self {
        case .select: "cursorarrow"
        case .crop: "crop"
        case .pen: "pencil"
        case .highlighter: "highlighter"
        case .arrow: "arrow.up.right"
        case .box: "rectangle"
        case .oval: "oval"
        case .text: "textformat"
        case .step: "1.circle"
        case .spotlight: "flashlight.on.fill"
        case .cover: "rectangle.fill"
        case .pixelate: "checkerboard.rectangle"
        }
    }
}

/// The window's background, which keeps the canvas fitted and centred.
final class EditorContainer: NSView {
    weak var canvas: EditorCanvas?
    /// Set when the frame grew: keep the picture where it is while the frame still fits.
    var keepPlace = false
    /// The frame's shadow, drawn by Core Animation behind the canvas: blurring it on every drawing
    /// of the canvas costs time.
    let shadowView: NSView = {
        let view = NSView()
        view.wantsLayer = true
        view.layer?.shadowOpacity = 0.25
        view.layer?.shadowRadius = 6
        view.layer?.shadowOffset = CGSize(width: 0, height: -2)
        return view
    }()

    override func layout() {
        super.layout()
        defer { keepPlace = false }
        guard let canvas else { return }
        // The canvas takes the whole window, so that marks can go past the picture.
        canvas.frame = bounds
        let crop = canvas.editor?.document.crop ?? .zero
        guard crop.width > 0, crop.height > 0 else { return }
        defer {
            shadowView.frame = canvas.frameInView
            shadowView.layer?.shadowPath = CGPath(rect: shadowView.bounds, transform: nil)
        }
        if keepPlace, canvas.room.contains(canvas.frameInView) { return canvas.needsDisplay = true }
        let room = canvas.room
        let zoom = min(1, room.width / crop.width, room.height / crop.height)
        let fitted = NSSize(width: (crop.width * zoom).rounded(), height: (crop.height * zoom).rounded())
        // Flipped: y down.
        let corner = NSPoint(x: (bounds.midX - fitted.width / 2).rounded(), y: (bounds.midY - fitted.height / 2).rounded())
        canvas.place(origin: NSPoint(x: corner.x - crop.minX * zoom, y: corner.y - crop.minY * zoom), zoom: zoom)
    }

    override var isFlipped: Bool { true }

    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() { layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor }
}

/// The capture with its marks; takes the pointer and the keys.
final class EditorCanvas: NSView, NSTextFieldDelegate, NSMenuItemValidation {
    private let image: CGImage
    var editor: Editor?
    weak var controller: EditorWindowController?
    /// Where the capture's point (0, 0) is in the view, and its points per capture point.
    private(set) var origin = NSPoint.zero
    private(set) var zoom: CGFloat = 1
    private var field: NSTextField?

    init(image: CGImage) {
        self.image = image
        super.init(frame: .zero)
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private var crop: CGRect { editor?.document.crop ?? .zero }

    func place(origin: NSPoint, zoom: CGFloat) {
        self.origin = origin
        self.zoom = zoom
        needsDisplay = true
        placeField()
    }

    /// From the view to the whole capture's points.
    func document(_ point: NSPoint) -> CGPoint { CGPoint(x: (point.x - origin.x) / zoom, y: (point.y - origin.y) / zoom) }
    func view(_ point: CGPoint) -> NSPoint { NSPoint(x: origin.x + point.x * zoom, y: origin.y + point.y * zoom) }
    /// The picture's frame in the view.
    var frameInView: NSRect { NSRect(origin: view(crop.origin), size: NSSize(width: crop.width * zoom, height: crop.height * zoom)) }
    /// Where the picture and its marks may be: the window less its margin.
    var room: NSRect { bounds.insetBy(dx: Tokens.Space.lg, dy: Tokens.Space.lg) }
    /// The room in the capture's points, for the editor's limit.
    private var limit: CGRect {
        let corner = document(room.origin)
        return CGRect(origin: corner, size: CGSize(width: room.width / zoom, height: room.height / zoom))
    }

    /// Light squares, meaning "clear in the result".
    private static let clear: NSColor = {
        let side = 8
        let image = NSImage(size: NSSize(width: side * 2, height: side * 2), flipped: false) { rect in
            Tokens.Color.editorClearA.setFill()
            rect.fill()
            Tokens.Color.editorClearB.setFill()
            NSRect(x: 0, y: 0, width: side, height: side).fill()
            NSRect(x: side, y: side, width: side, height: side).fill()
            return true
        }
        return NSColor(patternImage: image)
    }()

    override func draw(_ dirtyRect: NSRect) {
        let span = PerfSpan("capture.editDraw")
        let began = ProcessInfo.processInfo.systemUptime
        drawCanvas()
        Self.drawTimes.append(ProcessInfo.processInfo.systemUptime - began)
        span.end()
    }

    private func drawCanvas() {
        guard let editor, let context = NSGraphicsContext.current?.cgContext else { return }
        let frame = frameInView
        // Where the frame goes past the capture, the clear room shows.
        if !CGRect(origin: .zero, size: editor.document.size).contains(crop) {
            Self.clear.setFill()
            frame.fill()
        }
        context.saveGState()
        context.interpolationQuality = zoom == 1 ? .none : .high
        context.clip(to: frame)
        context.translateBy(x: origin.x, y: origin.y)
        context.scaleBy(x: zoom, y: zoom)
        // Covers, spotlights and pixelated areas being drawn stay on the capture, under the other marks.
        var onCapture: MarkKind?
        if case .mark(let kind) = editor.draft, kind.staysOnCapture { onCapture = kind }
        EditorRenderer.draw(editor.document, image: image, in: context, draft: onCapture, hiding: editor.typing?.editing)
        context.restoreGState()
        // What is being drawn may go past the frame, up to the room's edge.
        context.saveGState()
        context.translateBy(x: origin.x, y: origin.y)
        context.scaleBy(x: zoom, y: zoom)
        if case .mark(let kind) = editor.draft, !kind.staysOnCapture { EditorRenderer.draw(kind, in: context) }
        if let selection = editor.selection, let mark = editor.document.marks.first(where: { $0.id == selection }) {
            let outline = editor.bounds(of: mark.kind).insetBy(dx: -3, dy: -3)
            context.setStrokeColor(NSColor.controlAccentColor.cgColor)
            context.setLineWidth(1.5 / zoom)
            context.setLineDash(phase: 0, lengths: [4 / zoom, 3 / zoom])
            context.stroke(outline)
        }
        context.restoreGState()
        if case .crop(let rect) = editor.draft { drawCrop(rect, in: context) }
    }

    private func drawCrop(_ rect: CGRect, in context: CGContext) {
        let inView = NSRect(origin: view(rect.origin), size: NSSize(width: rect.width * zoom, height: rect.height * zoom))
        context.saveGState()
        context.setFillColor(Tokens.Color.captureDim.cgColor)
        context.addRect(bounds)
        context.addRect(inView)
        context.fillPath(using: .evenOdd)
        context.setStrokeColor(Tokens.Color.captureEdge.cgColor)
        context.setLineWidth(1)
        context.stroke(inView.insetBy(dx: 0.5, dy: 0.5))
        context.restoreGState()
        let label = "\(Int(rect.width.rounded())) × \(Int(rect.height.rounded()))" as NSString
        let attributes: [NSAttributedString.Key: Any] = [.font: Tokens.Typeface.measure, .foregroundColor: NSColor.white]
        let size = label.size(withAttributes: attributes)
        let box = NSRect(x: inView.minX, y: max(0, inView.minY - size.height - 8), width: size.width + 8, height: size.height + 4)
        NSColor(white: 0, alpha: 0.65).setFill()
        NSBezierPath(roundedRect: box, xRadius: 4, yRadius: 4).fill()
        label.draw(at: NSPoint(x: box.minX + 4, y: box.minY + 2), withAttributes: attributes)
    }

    // MARK: Pointer

    override func resetCursorRects() {
        let cursor: NSCursor = switch editor?.tool {
        case .select?: .arrow
        case .text?: .iBeam
        default: .crosshair
        }
        addCursorRect(bounds, cursor: cursor)
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        controller?.commitTyping()
        let point = document(convert(event.locationInWindow, from: nil))
        let limit = limit
        controller?.update {
            $0.limit = limit
            $0.pointerDown(at: point, clickCount: event.clickCount)
        }
    }

    /// For live checks: how long each drawing of the canvas took, in seconds.
    nonisolated(unsafe) static var drawTimes: [Double] = []

    override func mouseDragged(with event: NSEvent) {
        let point = document(convert(event.locationInWindow, from: nil))
        let shift = event.modifierFlags.contains(.shift)
        controller?.update { $0.pointerDragged(to: point, constrained: shift) }
    }

    override func mouseUp(with event: NSEvent) {
        let point = document(convert(event.locationInWindow, from: nil))
        let shift = event.modifierFlags.contains(.shift)
        controller?.update { $0.pointerUp(at: point, constrained: shift) }
    }

    // MARK: Keys

    override func keyDown(with event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([.capsLock, .numericPad, .function])
        switch event.keyCode {
        case 53:
            var dropped = false
            controller?.update { dropped = $0.cancel() }
            if !dropped { controller?.requestClose() }
            return
        case 51, 117:
            controller?.update { $0.deleteSelection() }
            return
        default: break
        }
        if flags.isEmpty, let character = event.charactersIgnoringModifiers?.lowercased().first,
           let tool = EditorTool.allCases.first(where: { $0.key == character }) {
            return controller?.choose(tool) ?? ()
        }
        super.keyDown(with: event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([.capsLock, .numericPad, .function])
        guard flags.contains(.command), window?.firstResponder === self else { return super.performKeyEquivalent(with: event) }
        switch (event.charactersIgnoringModifiers?.lowercased(), flags.contains(.shift)) {
        case ("z", false): undo(nil)
        case ("z", true): redo(nil)
        case ("c", false): copy(nil)
        case ("s", false): controller?.save()
        case ("w", false): controller?.requestClose()
        case ("\r", false): controller?.done()
        default: return super.performKeyEquivalent(with: event)
        }
        return true
    }

    // The Edit menu, through the responder chain.
    @objc func undo(_ sender: Any?) { controller?.update { $0.undo() } }
    @objc func redo(_ sender: Any?) { controller?.update { $0.redo() } }
    @objc func copy(_ sender: Any?) { controller?.copyResult() }
    @objc func delete(_ sender: Any?) { controller?.update { $0.deleteSelection() } }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(undo(_:)): editor?.canUndo ?? false
        case #selector(redo(_:)): editor?.canRedo ?? false
        case #selector(delete(_:)): editor?.selection != nil
        default: true
        }
    }

    // MARK: Text

    var typedText: String { field?.stringValue ?? "" }

    /// Shows the field for the text being typed, or takes it away.
    func typing(_ request: Editor.TextRequest?) {
        guard let request else {
            field?.removeFromSuperview()
            field = nil
            return
        }
        guard field == nil else { return }
        let field = NSTextField(string: request.text)
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.textColor = EditorRenderer.ns(request.color.rgba)
        field.delegate = self
        field.cell?.wraps = false
        field.cell?.isScrollable = true
        field.setAccessibilityLabel("Text")
        // Shows where the text goes while it is empty.
        field.wantsLayer = true
        field.layer?.borderColor = NSColor.controlAccentColor.cgColor
        field.layer?.borderWidth = 1
        field.layer?.cornerRadius = 3
        addSubview(field)
        self.field = field
        placeField()
        window?.makeFirstResponder(field)
    }

    private func placeField() {
        guard let field, let request = editor?.typing else { return }
        field.font = EditorRenderer.font(request.size.fontSize * zoom)
        let origin = view(request.at)
        let measured = EditorRenderer.measure(field.stringValue + "MM", request.size.fontSize * zoom)
        // A text field draws its text 2 points in.
        field.frame = NSRect(x: origin.x - 2, y: origin.y, width: max(120, measured.width + 8), height: measured.height + 2)
    }

    func controlTextDidChange(_ notification: Notification) { placeField() }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.insertNewline(_:)):
            controller?.commitTyping()
            window?.makeFirstResponder(self)
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            controller?.update { _ = $0.cancel() }
            window?.makeFirstResponder(self)
            return true
        default:
            return false
        }
    }
}

extension CaptureFixtures {
    /// An editor window for the snapshot gallery, with marks of every kind; not on screen.
    public static func editor(crop: Bool = false, selected: Bool = true, typing: Bool = false, cropping: Bool = false, grown: Bool = false, annotations: Bool = false) -> NSWindow? {
        guard let screen = screen(dark: false), let cut = screen.cropping(to: CGRect(x: 160, y: 200, width: 1200, height: 760)) else { return nil }
        let request = PinRequest(picture: CapturedPicture(image: cut, scale: 2), png: Data(), frame: nil, display: display)
        let controller = EditorWindowController(request)
        controller.update { editor in
            if annotations {
                // Each new tool once: a spotlight on the left, steps in it, an oval, a highlight, a pixelated area.
                editor.choose(.spotlight)
                editor.pointerDown(at: CGPoint(x: 20, y: 20))
                editor.pointerUp(at: CGPoint(x: 330, y: 250))
                editor.choose(.step)
                for point in [CGPoint(x: 60, y: 60), CGPoint(x: 150, y: 120), CGPoint(x: 260, y: 200)] {
                    editor.pointerDown(at: point)
                    editor.pointerUp(at: point)
                }
                editor.choose(.oval)
                editor.pointerDown(at: CGPoint(x: 380, y: 40))
                editor.pointerUp(at: CGPoint(x: 560, y: 110))
                editor.choose(.yellow)
                editor.choose(.highlighter)
                editor.pointerDown(at: CGPoint(x: 370, y: 170))
                editor.pointerUp(at: CGPoint(x: 570, y: 170), constrained: true)
                editor.choose(.pixelate)
                editor.pointerDown(at: CGPoint(x: 380, y: 260))
                editor.pointerUp(at: CGPoint(x: 560, y: 330))
                editor.choose(.highlighter)
            }
            if crop {
                editor.choose(.crop)
                editor.pointerDown(at: CGPoint(x: 40, y: 30))
                editor.pointerUp(at: CGPoint(x: 520, y: 340))
            }
            guard !annotations else { return }
            editor.choose(.box)
            editor.pointerDown(at: CGPoint(x: 150, y: 60))
            editor.pointerUp(at: CGPoint(x: 380, y: 140))
            editor.choose(.arrow)
            editor.pointerDown(at: CGPoint(x: 420, y: 260))
            editor.pointerUp(at: CGPoint(x: 330, y: 150))
            editor.choose(.cover)
            editor.pointerDown(at: CGPoint(x: 160, y: 205))
            editor.pointerUp(at: CGPoint(x: 330, y: 230))
            editor.choose(.text)
            editor.pointerDown(at: CGPoint(x: 400, y: 270))
            editor.finishTyping("Click here")
            // A circle drawn by hand round a line of text, and an underline.
            editor.choose(.pen)
            editor.pointerDown(at: CGPoint(x: 470, y: 60))
            for step in 1...40 {
                let angle = CGFloat(step) / 40 * 2.1 * .pi
                editor.pointerDragged(to: CGPoint(x: 470 + 75 * cos(angle) - 75 + CGFloat(step) * 0.3, y: 60 + 28 * sin(angle)))
            }
            editor.pointerUp(at: CGPoint(x: 405, y: 55))
            editor.pointerDown(at: CGPoint(x: 60, y: 300))
            editor.pointerUp(at: CGPoint(x: 220, y: 302), constrained: true)
            if grown {
                // A note to the right of the capture, underlined past its bottom edge.
                editor.choose(.text)
                editor.pointerDown(at: CGPoint(x: 560, y: 340))
                editor.finishTyping("Not this one")
                editor.choose(.pen)
                editor.pointerDown(at: CGPoint(x: 555, y: 372))
                editor.pointerUp(at: CGPoint(x: 700, y: 374), constrained: true)
            }
            editor.choose(.arrow)
            if selected {
                editor.choose(.select)
                editor.pointerDown(at: CGPoint(x: 150, y: 100))
                editor.pointerUp(at: CGPoint(x: 150, y: 100))
            }
            if cropping {
                editor.choose(.crop)
                editor.pointerDown(at: CGPoint(x: 60, y: 40))
                editor.pointerDragged(to: CGPoint(x: 470, y: 300))
            }
            if typing {
                editor.choose(.text)
                editor.pointerDown(at: CGPoint(x: 60, y: 320))
            }
        }
        controller.window.setContentSize(NSSize(width: 900, height: 480))
        controller.window.contentView?.layoutSubtreeIfNeeded()
        if typing { controller.canvas.typing(nil); controller.canvas.typing(controller.editor.typing) }
        objc_setAssociatedObject(controller.window, &fixtureKey, controller, .OBJC_ASSOCIATION_RETAIN)
        return controller.window
    }
}

@MainActor private var fixtureKey = 0
