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

    private let background: HUDBackgroundView
    private let scrollView = NSScrollView()
    private let documentView = DocumentView()
    private let emptyLabel = NSTextField(labelWithString: "No windows open")
    private var tiles: [TileView] = []
    private var pool: [TileView] = []
    private var items: [WindowSnapshot] = []
    private var selection: Int?
    /// nil when thumbnails are off.
    private var thumbnails: [WindowID: CGImage]?
    private var frames: [CGRect] = []
    private var pressedTile: Int?
    private var selectionFollowsPointer = false
    private let icon: (Int32) -> NSImage?
    private let metrics: TileMetrics

    /// The pointer moved over a tile; the second value is its position on screen.
    public var onPointerMoved: ((_ index: Int, _ screenPoint: CGPoint) -> Void)?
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
            rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self, userInfo: nil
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
        pressedTile = nil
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
                    window: window, icon: icon(window.pid), thumbnail: thumbnails?[window.id],
                    slotHeight: layout.slotHeight, position: index + 1, total: items.count
                )
                tile.onPress = { [weak self] in self?.onActivate?(index) }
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
            if !selectionFollowsPointer { revealSelection() }
        }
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
        guard let index = tileIndex(at: event), let window else { return }
        selectionFollowsPointer = true
        onPointerMoved?(index, window.convertPoint(toScreen: event.locationInWindow))
        selectionFollowsPointer = false
    }

    public override func mouseDown(with event: NSEvent) {
        pressedTile = tileIndex(at: event)
    }

    public override func mouseUp(with event: NSEvent) {
        defer { pressedTile = nil }
        // Like any button, releasing elsewhere takes the click back.
        guard let pressedTile, pressedTile == tileIndex(at: event) else { return }
        onActivate?(pressedTile)
    }

    public override func scrollWheel(with event: NSEvent) {
        scrollView.scrollWheel(with: event)
    }

    private func tileIndex(at event: NSEvent) -> Int? {
        let point = documentView.convert(event.locationInWindow, from: nil)
        guard documentView.visibleRect.contains(point) else { return nil }
        return frames.firstIndex { $0.contains(point) }
    }

    /// The spoken description of the current selection, if any.
    public var selectionAnnouncement: String? {
        guard let selection, items.indices.contains(selection) else { return items.isEmpty ? "No windows open" : nil }
        return SelectionAnnouncement.text(for: items[selection], position: selection + 1, total: items.count)
    }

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
