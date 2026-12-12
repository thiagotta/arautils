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
    private let icon: (Int32) -> NSImage?
    private let metrics: TileMetrics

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
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Shows these windows and returns the size the panel should take on a screen whose usable
    /// area is `visibleSize`.
    @discardableResult
    public func show(items: [WindowSnapshot], selection: Int?, visibleSize: CGSize) -> CGSize {
        self.items = items
        self.selection = selection
        let layout = TileLayout.compute(aspectRatios: items.map { _ in nil }, visibleSize: visibleSize, metrics: metrics)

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
                tile.configure(window: window, icon: icon(window.pid), slotHeight: layout.slotHeight, position: index + 1, total: items.count)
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
            revealSelection()
        }
    }

    /// The spoken description of the current selection, if any.
    public var selectionAnnouncement: String? {
        guard let selection, items.indices.contains(selection) else { return items.isEmpty ? "No windows open" : nil }
        return SelectionAnnouncement.text(for: items[selection], position: selection + 1, total: items.count)
    }

    public var currentItems: [WindowSnapshot] { items }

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
