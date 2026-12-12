import AppKit
import AraDesign
import SwitcherCore

/// Everything inside the switcher panel: background, scrolling grid of tiles, empty state.
/// It has no window dependencies, so the snapshot gallery can render it offscreen.
@MainActor
public final class SwitcherContentView: NSView {
    private final class DocumentView: NSView {
        override var isFlipped: Bool { true }
    }

    /// What is under the pointer: a tile, and the button on it if the point is on one.
    private struct Target: Equatable {
        var tile: Int
        var control: WindowAction?
    }

    enum PointerButton { case primary, middle }

    private let background: HUDBackgroundView
    private let scrollView = NSScrollView()
    private let documentView = DocumentView()
    private let emptyLabel = NSTextField(labelWithString: "No windows to show")
    private var tiles: [TileView] = []
    private var pool: [TileView] = []
    private var items: [WindowSnapshot] = []
    private var selection: Int?
    /// nil when thumbnails are off.
    private var thumbnails: [WindowID: CGImage]?
    private var frames: [CGRect] = []
    /// The button held down and what it was pressed on. Forgotten when tiles move.
    private var pressed: (button: PointerButton, target: Target)?
    private var clicksIgnoredUntil: TimeInterval = 0
    private var isArmed = true
    /// The tile showing its window controls.
    private var hoveredTile: Int?
    private var selectionFollowsPointer = false
    private let icon: (Int32) -> NSImage?
    private let metrics: TileMetrics

    /// The pointer moved over a tile; the second value is its position on screen. Returns whether
    /// the movement was deliberate, in which case the tile shows its controls.
    public var onPointerMoved: ((_ index: Int, _ screenPoint: CGPoint) -> Bool)?
    /// A window action was chosen with the pointer or by assistive technology.
    public var onAction: ((WindowAction, _ index: Int) -> Void)?
    /// A tile was clicked or pressed by assistive technology.
    public var onActivate: ((Int) -> Void)?

    public init(backgroundStyle: HUDBackgroundView.Style? = nil, metrics: TileMetrics = TileMetrics(), icon: @escaping (Int32) -> NSImage?) {
        self.background = HUDBackgroundView(style: backgroundStyle)
        self.metrics = metrics
        self.icon = icon
        super.init(frame: .zero)

        background.frame = bounds
        background.autoresizingMask = [.width, .height]
        addSubview(background)

        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.scrollerStyle = .overlay
        scrollView.verticalScrollElasticity = .none
        scrollView.automaticallyAdjustsContentInsets = false
        scrollView.documentView = documentView
        background.contentView.addSubview(scrollView)

        emptyLabel.font = Tokens.Typeface.empty
        emptyLabel.textColor = .secondaryLabelColor
        emptyLabel.alignment = .center
        emptyLabel.isHidden = true
        background.contentView.addSubview(emptyLabel)

        // `mouseMoved`, not `mouseEntered`: the latter fires for a pointer that is merely resting
        // where the panel appears.
        addTrackingArea(NSTrackingArea(
            rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil
        ))
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Shows these windows and returns the size the panel should take on a screen whose usable
    /// area is `visibleSize`. With thumbnails on, tiles take the shape of their windows; with
    /// `thumbnails` nil they are uniform and show icons.
    @discardableResult
    public func show(
        items: [WindowSnapshot], selection: Int?, thumbnails: [WindowID: CGImage]? = nil, visibleSize: CGSize
    ) -> CGSize {
        self.items = items
        self.selection = selection
        self.thumbnails = thumbnails
        pressed = nil
        // Tiles may have moved; the buttons come back once the pointer is moved on purpose.
        showControls(on: nil)
        let layout = TileLayout.compute(
            aspectRatios: items.map { thumbnails == nil ? nil : $0.aspectRatio }, visibleSize: visibleSize, metrics: metrics
        )
        frames = layout.frames

        withoutAnimation {
            setFrameSize(layout.panelSize)
            let inset = metrics.panelPadding
            emptyLabel.isHidden = !items.isEmpty
            scrollView.isHidden = items.isEmpty
            if items.isEmpty {
                let height = ceil(emptyLabel.intrinsicContentSize.height)
                emptyLabel.frame = NSRect(x: inset, y: ((layout.panelSize.height - height) / 2).rounded(), width: layout.panelSize.width - 2 * inset, height: height)
            }
            scrollView.frame = NSRect(x: inset, y: inset, width: layout.contentSize.width, height: layout.panelSize.height - 2 * inset)
            documentView.frame = NSRect(origin: .zero, size: layout.contentSize)

            resizePool(to: items.count)
            for (index, window) in items.enumerated() {
                let tile = tiles[index]
                tile.frame = layout.frames[index]
                tile.configure(
                    window: window, icon: icon(window.pid), showsPictures: thumbnails != nil,
                    thumbnail: thumbnails?[window.id],
                    slotHeight: layout.slotHeight, position: index + 1, total: items.count
                )
                tile.onPress = { [weak self] in self?.onActivate?(index) }
                tile.onAction = { [weak self] action in self?.onAction?(action, index) }
                tile.isArmed = isArmed
                tile.isSelected = index == selection
            }
            revealSelection()
        }
        return layout.panelSize
    }

    public func select(_ index: Int) {
        guard tiles.indices.contains(index) else { return }
        withoutAnimation {
            if let previous = selection, tiles.indices.contains(previous) { tiles[previous].isSelected = false }
            tiles[index].isSelected = true
            selection = index
            // The tile under the pointer is already in view; scrolling would move it away.
            if !selectionFollowsPointer {
                showControls(on: nil)
                revealSelection()
            }
        }
    }

    /// Shows whether releasing the hold modifier will switch to the selection.
    public func setArmed(_ isArmed: Bool) {
        self.isArmed = isArmed
        withoutAnimation { tiles.forEach { $0.isArmed = isArmed } }
    }

    /// Shows a window's new state in place.
    public func update(_ window: WindowSnapshot, at index: Int) {
        guard items.indices.contains(index), items[index].id == window.id else { return }
        items[index] = window
        withoutAnimation { tiles[index].showState(of: window, position: index + 1, total: items.count) }
    }

    /// Shows the window controls on one tile only, or on none.
    public func showControls(on index: Int?) {
        guard index != hoveredTile else { return }
        withoutAnimation {
            if let hoveredTile, tiles.indices.contains(hoveredTile) { tiles[hoveredTile].showsControls = false }
            if let index, tiles.indices.contains(index) { tiles[index].showsControls = true }
        }
        hoveredTile = index
    }

    /// Replaces one window's picture in place.
    public func setThumbnail(_ image: CGImage, for window: WindowID) {
        guard thumbnails != nil, let index = items.firstIndex(where: { $0.id == window }) else { return }
        thumbnails?[window] = image
        withoutAnimation { tiles[index].thumbnail = image }
    }

    /// Lets go of window pictures while the panel is hidden, so closed windows are not kept alive
    /// in memory by tiles nobody can see.
    public func releaseThumbnails() {
        thumbnails = nil
        withoutAnimation {
            tiles.forEach { $0.thumbnail = nil }
        }
    }

    public func index(from index: Int, movingRows delta: Int) -> Int? {
        TileLayout.index(from: index, movingRows: delta, in: frames)
    }

    // MARK: Pointer

    /// The content view handles the pointer itself, so one place decides what a point means.
    public override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }

    /// The panel is never key, so the first click must count.
    public override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    public override func mouseMoved(with event: NSEvent) {
        guard let window else { return }
        guard let index = target(at: event.locationInWindow)?.tile else {
            showControls(on: nil)
            return
        }
        selectionFollowsPointer = true
        let isDeliberate = onPointerMoved?(index, window.convertPoint(toScreen: event.locationInWindow)) ?? false
        selectionFollowsPointer = false
        if isDeliberate { showControls(on: index) }
    }

    public override func mouseExited(with event: NSEvent) {
        showControls(on: nil)
    }

    public override func mouseDown(with event: NSEvent) {
        press(.primary, at: event.locationInWindow, time: event.timestamp)
    }

    public override func mouseUp(with event: NSEvent) {
        release(.primary, at: event.locationInWindow)
    }

    public override func otherMouseDown(with event: NSEvent) {
        if event.buttonNumber == 2 { press(.middle, at: event.locationInWindow, time: event.timestamp) }
    }

    public override func otherMouseUp(with event: NSEvent) {
        if event.buttonNumber == 2 { release(.middle, at: event.locationInWindow) }
    }

    /// Ignores clicks until this time, on the clock of `NSEvent.timestamp`. Used when a tile has
    /// gone and the second half of a double click would land on the one that took its place.
    public func ignoreClicks(until time: TimeInterval) {
        clicksIgnoredUntil = time
    }

    func press(_ button: PointerButton, at point: NSPoint, time: TimeInterval) {
        guard time >= clicksIgnoredUntil, let target = target(at: point) else {
            pressed = nil
            return
        }
        pressed = (button, target)
    }

    func release(_ button: PointerButton, at point: NSPoint) {
        defer { pressed = nil }
        // Like any button, releasing elsewhere takes the click back.
        guard let pressed, pressed.button == button, let target = target(at: point), target.tile == pressed.target.tile
        else { return }
        switch button {
        case .middle:
            onAction?(.close, target.tile)
        case .primary:
            guard target.control == pressed.target.control else { return }
            if let control = target.control {
                onAction?(control, target.tile)
            } else {
                onActivate?(target.tile)
            }
        }
    }

    public override func scrollWheel(with event: NSEvent) {
        scrollView.scrollWheel(with: event)
    }

    private func target(at windowPoint: NSPoint) -> Target? {
        let point = documentView.convert(windowPoint, from: nil)
        guard documentView.visibleRect.contains(point), let index = frames.firstIndex(where: { $0.contains(point) }),
              tiles.indices.contains(index)
        else { return nil }
        return Target(tile: index, control: tiles[index].control(at: tiles[index].convert(point, from: documentView)))
    }

    /// The spoken description of the current selection, if any.
    public var selectionAnnouncement: String? {
        guard let selection, items.indices.contains(selection) else { return items.isEmpty ? "No windows to show" : nil }
        return SelectionAnnouncement.text(for: items[selection], position: selection + 1, total: items.count)
    }

    func control(at windowPoint: NSPoint) -> WindowAction? { target(at: windowPoint)?.control }

    /// The middle of a tile, in window coordinates.
    func center(ofTile index: Int) -> NSPoint {
        documentView.convert(NSPoint(x: frames[index].midX, y: frames[index].midY), to: nil)
    }

    public var currentSelection: Int? { selection }
    public var currentItems: [WindowSnapshot] { items }
    public var currentThumbnails: [WindowID: CGImage]? { thumbnails }

    private func resizePool(to count: Int) {
        while tiles.count < count {
            let tile = pool.popLast() ?? TileView()
            documentView.addSubview(tile)
            tiles.append(tile)
        }
        while tiles.count > count {
            let tile = tiles.removeLast()
            tile.removeFromSuperview()
            tile.isSelected = false
            tile.thumbnail = nil
            tile.showsControls = false
            pool.append(tile)
        }
    }

    private func revealSelection() {
        guard let selection, tiles.indices.contains(selection) else {
            documentView.scroll(.zero)
            return
        }
        documentView.scrollToVisible(tiles[selection].frame)
    }
}
