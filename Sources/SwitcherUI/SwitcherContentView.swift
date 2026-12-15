import AppKit
import AraCore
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
    private static let noWindows = "No windows to show"
    private let emptyLabel = NSTextField(labelWithString: SwitcherContentView.noWindows)
    let searchField = SearchFieldView()
    private let sectionLabel = NSTextField(labelWithString: "Tabs")
    private let note = SearchNoteView()
    /// The tabs among the search results. Their indices follow those of the tiles.
    private var rows: [TabRowView] = []
    private var spareRows: [TabRowView] = []

    /// What stays the same while searching, and what was found last.
    private struct Search {
        var width: CGFloat
        var slotHeight: CGFloat
        var maximumHeight: CGFloat
        var results: SearchResults
    }
    private var search: Search?
    private var slotHeight: CGFloat = 0
    private var tiles: [TileView] = []
    private var pool: [TileView] = []
    private var items: [WindowSnapshot] = []
    private var selection: Int?
    /// nil when thumbnails are off.
    private var thumbnails: [WindowID: CGImage]?
    /// The badges of apps, by process.
    private var badges: [Int32: String] = [:]
    private var frames: [CGRect] = []
    /// What is being dragged over the panel, when it is files.
    private var dragged: (files: [URL], apps: Set<Int32>) = ([], [])
    /// Counts drags, so that a late answer about an earlier one is not used.
    private var dragNumber = 0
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
    /// Files are being dragged over the panel: which apps open them?
    public var onFiles: (([URL], _ answer: @escaping @MainActor (Set<Int32>) -> Void) -> Void)?
    /// Files were dropped on a tile. Returns whether they are opened.
    public var onDrop: (([URL], _ index: Int) -> Bool)?
    /// The text in the search field changed.
    public var onSearchText: ((String) -> Void)?
    /// The user wants to allow the browsers in the note.
    public var onAllowTabs: (() -> Void)? {
        didSet { note.onAllow = onAllowTabs }
    }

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

        sectionLabel.font = Tokens.Typeface.section
        sectionLabel.textColor = .secondaryLabelColor
        sectionLabel.isHidden = true
        documentView.addSubview(sectionLabel)
        searchField.isHidden = true
        searchField.onChange = { [weak self] text in self?.onSearchText?(text) }
        background.contentView.addSubview(searchField)
        background.contentView.addSubview(note)

        // Anything, because pointing at a window selects it whatever is being dragged. Image views
        // take part in drags by default and would cut holes into the panel, so only the search
        // field keeps its own, for dropping text into it.
        registerForDraggedTypes(Self.draggedTypes)
        background.leaveDragsToSuperview(except: searchField.field)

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
        endSearch()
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
        slotHeight = layout.slotHeight

        withoutAnimation {
            setFrameSize(layout.panelSize)
            let inset = metrics.panelPadding
            emptyLabel.isHidden = !items.isEmpty
            scrollView.isHidden = items.isEmpty
            if items.isEmpty { showMessage(Self.noWindows, in: NSRect(origin: .zero, size: layout.panelSize).insetBy(dx: inset, dy: 0)) }
            scrollView.frame = NSRect(x: inset, y: inset, width: layout.contentSize.width, height: layout.panelSize.height - 2 * inset)
            documentView.frame = NSRect(origin: .zero, size: layout.contentSize)

            configureTiles()
            revealSelection()
        }
        return layout.panelSize
    }

    private func showMessage(_ text: String, in area: NSRect) {
        emptyLabel.stringValue = text
        let height = ceil(emptyLabel.intrinsicContentSize.height)
        emptyLabel.frame = NSRect(x: area.minX, y: (area.midY - height / 2).rounded(), width: area.width, height: height)
    }

    private func configureTiles(matches: [SearchResults.WindowMatch] = []) {
        resizePool(to: items.count)
        let counts = DockBadge.places(badges, among: items)
        for (index, window) in items.enumerated() {
            let tile = tiles[index]
            tile.frame = frames[index]
            tile.configure(
                window: window, icon: icon(window.pid), showsPictures: thumbnails != nil,
                thumbnail: thumbnails?[window.id], slotHeight: slotHeight, position: index + 1, total: count, count: counts[index],
                caption: matches.indices.contains(index) ? matches[index].caption : nil
            )
            tile.onPress = { [weak self] in self?.onActivate?(index) }
            tile.onAction = { [weak self] action in self?.onAction?(action, index) }
            tile.isArmed = isArmed
            tile.isSelected = index == selection
        }
    }

    /// Windows and tabs together.
    private var count: Int { tiles.count + rows.count }

    private func setSelected(_ isSelected: Bool, at index: Int) {
        if tiles.indices.contains(index) {
            tiles[index].isSelected = isSelected
        } else if rows.indices.contains(index - tiles.count) {
            rows[index - tiles.count].isSelected = isSelected
        }
    }

    // MARK: Search

    public var maximumHeightFraction: CGFloat { metrics.maxHeightFraction }

    /// How far the panel's top edge goes up when the field appears above the tiles.
    public var searchFieldSpace: CGFloat { metrics.searchFieldHeight + Tokens.Space.sm }

    /// Adds the search field above the windows on screen, and returns the panel's new size. It does
    /// not get higher than `maximumHeight`, apart from the note.
    @discardableResult
    public func beginSearch(includesTabs: Bool, maximumHeight: CGFloat) -> CGSize {
        searchField.prepare(includesTabs: includesTabs)
        var results = SearchResults()
        results.windows = items.map { .init(window: $0) }
        search = Search(
            width: max(metrics.searchMinimumWidth, frame.width),
            slotHeight: slotHeight > 0 ? slotHeight : metrics.slotHeights.first ?? 112,
            maximumHeight: maximumHeight, results: results
        )
        return layoutSearch()
    }

    /// For previews; the user types.
    public func setSearchText(_ text: String) { searchField.field.stringValue = text }

    /// Shows what was found, and returns the panel's new size.
    @discardableResult
    public func show(_ results: SearchResults, selection: Int?) -> CGSize {
        guard search != nil else { return frame.size }
        search?.results = results
        items = results.windows.map(\.window)
        self.selection = selection
        pressed = nil
        showControls(on: nil)
        return layoutSearch()
    }

    /// Names the browsers whose tabs are missing, and returns the panel's new size.
    @discardableResult
    public func offerTabs(of browsers: [String]) -> CGSize {
        guard search != nil else { return frame.size }
        note.browsers = browsers
        return layoutSearch(keepsScrolling: true)
    }

    private func layoutSearch(keepsScrolling: Bool = false) -> CGSize {
        guard let search else { return frame.size }
        let inset = metrics.panelPadding
        let width = search.width - 2 * inset
        slotHeight = search.slotHeight
        let layout = SearchLayout.compute(
            aspectRatios: items.map { thumbnails == nil ? nil : $0.aspectRatio }, tabCount: search.results.tabs.count,
            isFiltered: search.results.isFiltered, width: width, slotHeight: slotHeight, metrics: metrics
        )
        frames = layout.frames
        let top = inset + searchFieldSpace
        let viewport = min(layout.contentHeight, max(metrics.messageHeight, search.maximumHeight - top - inset))
        let noteSpace = note.browsers.isEmpty ? 0 : Tokens.Space.sm + metrics.noteHeight
        let size = CGSize(width: search.width, height: top + viewport + noteSpace + inset)

        withoutAnimation {
            setFrameSize(size)
            searchField.isHidden = false
            searchField.frame = NSRect(x: inset, y: size.height - inset - metrics.searchFieldHeight, width: width, height: metrics.searchFieldHeight)
            note.frame = NSRect(x: inset, y: inset, width: width, height: metrics.noteHeight)
            let area = NSRect(x: inset, y: size.height - top - viewport, width: width, height: viewport)
            let isEmpty = search.results.count == 0
            emptyLabel.isHidden = !isEmpty
            scrollView.isHidden = isEmpty
            if isEmpty { showMessage(search.results.isFiltered ? "No matches" : Self.noWindows, in: area) }
            scrollView.frame = area
            documentView.frame = NSRect(origin: .zero, size: CGSize(width: width, height: layout.contentHeight))

            resizeRows(to: search.results.tabs.count)
            configureTiles(matches: search.results.windows)
            for (offset, match) in search.results.tabs.enumerated() {
                let index = tiles.count + offset
                rows[offset].frame = frames[index]
                rows[offset].configure(match, icon: icon(match.tab.pid), position: index + 1, total: count)
                rows[offset].onPress = { [weak self] in self?.onActivate?(index) }
                rows[offset].isSelected = index == selection
            }
            sectionLabel.isHidden = layout.sectionY == nil
            if let y = layout.sectionY {
                let height = ceil(sectionLabel.intrinsicContentSize.height)
                sectionLabel.frame = NSRect(x: Tokens.Space.sm, y: y + ((metrics.sectionHeight - height) / 2).rounded(), width: width, height: height)
            }
            if !keepsScrolling { revealSelection() }
        }
        return size
    }

    private func resizeRows(to count: Int) {
        while rows.count < count {
            let row = spareRows.popLast() ?? TabRowView()
            row.leaveDragsToSuperview()
            documentView.addSubview(row)
            rows.append(row)
        }
        while rows.count > count {
            let row = rows.removeLast()
            row.removeFromSuperview()
            row.clear()
            spareRows.append(row)
        }
    }

    /// Takes the search field away again and forgets what was found.
    public func endSearch() {
        guard search != nil else { return }
        search = nil
        searchField.field.stringValue = ""
        searchField.isHidden = true
        sectionLabel.isHidden = true
        note.browsers = []
        resizeRows(to: 0)
    }

    public func select(_ index: Int) {
        guard frames.indices.contains(index) else { return }
        withoutAnimation {
            if let previous = selection { setSelected(false, at: previous) }
            setSelected(true, at: index)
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

    /// Shows these badges on the tiles in place, and on tiles shown later.
    public func setBadges(_ badges: [Int32: String]) {
        guard badges != self.badges else { return }
        self.badges = badges
        let counts = DockBadge.places(badges, among: items)
        withoutAnimation {
            for (index, tile) in tiles.enumerated() {
                tile.showState(of: items[index], position: index + 1, total: count, count: counts[index])
            }
        }
    }

    /// Shows a window's new state in place.
    public func update(_ window: WindowSnapshot, at index: Int) {
        guard items.indices.contains(index), items[index].id == window.id else { return }
        items[index] = window
        let badge = DockBadge.places(badges, among: items)[index]
        withoutAnimation { tiles[index].showState(of: window, position: index + 1, total: count, count: badge) }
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
        guard thumbnails != nil else { return }
        // Kept also for windows a search leaves out at the moment.
        thumbnails?[window] = image
        guard let index = items.firstIndex(where: { $0.id == window }) else { return }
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
        guard let view = super.hitTest(point) else { return nil }
        return view.isDescendant(of: searchField) || view.isDescendant(of: note) ? view : self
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

    // MARK: Dragging

    private static let draggedTypes: [NSPasteboard.PasteboardType] = [
        .fileURL, .URL, .string, .rtf, .rtfd, .html, .tiff, .png, .pdf, .color, .sound, .multipleTextSelection,
        .init("public.data"), .init("public.item"), .init("public.content"), .init("com.apple.webarchive"),
    ] + NSFilePromiseReceiver.readableDraggedTypes.map { NSPasteboard.PasteboardType($0) }

    public override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        Log.switcher.notice("Drag entered the panel")
        let files = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        dragBegan(files)
        return draggingUpdated(sender)
    }

    /// Also called from time to time while the pointer rests, so an answer that came late counts.
    public override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        drag(to: sender.draggingLocation, allowed: sender.draggingSourceOperationMask)
    }

    public override func draggingExited(_ sender: (any NSDraggingInfo)?) {
        Log.switcher.notice("Drag left the panel")
        dragEnded()
    }
    public override func draggingEnded(_ sender: any NSDraggingInfo) {
        Log.switcher.notice("Drag ended over the panel")
        dragEnded()
    }
    public override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        let isTaken = drop(at: sender.draggingLocation)
        Log.switcher.notice("Drop on the panel, taken \(isTaken, privacy: .public)")
        return isTaken
    }

    func dragBegan(_ files: [URL]) {
        dragNumber += 1
        dragged = (files, [])
        showControls(on: nil)
        let number = dragNumber
        guard !files.isEmpty else { return }
        onFiles?(files) { [weak self] apps in
            guard let self, self.dragNumber == number else { return }
            self.dragged.apps = apps
        }
    }

    func dragEnded() {
        dragNumber += 1
        dragged = ([], [])
    }

    /// Selects the tile under the pointer, and says what dropping would do there.
    func drag(to point: NSPoint, allowed: NSDragOperation, time: TimeInterval = ProcessInfo.processInfo.systemUptime) -> NSDragOperation {
        guard let window, let index = target(at: point)?.tile else { return [] }
        selectionFollowsPointer = true
        _ = onPointerMoved?(index, window.convertPoint(toScreen: point))
        selectionFollowsPointer = false
        guard takesDrop(index, time) else { return [] }
        // The app opens the files where they are, whatever this is called; a copy has a + at the
        // pointer. The modifiers held for the switcher limit what is allowed. Never a move, after
        // which the source may remove the file.
        return [.copy, .generic, .link].first(where: allowed.contains) ?? []
    }

    func drop(at point: NSPoint, time: TimeInterval = ProcessInfo.processInfo.systemUptime) -> Bool {
        guard let index = target(at: point)?.tile, takesDrop(index, time) else { return false }
        return onDrop?(dragged.files, index) ?? false
    }

    /// Like clicks, a drop does not count just after a tile has gone and others have closed up.
    private func takesDrop(_ index: Int, _ time: TimeInterval) -> Bool {
        time >= clicksIgnoredUntil && items.indices.contains(index) && !dragged.files.isEmpty && dragged.apps.contains(items[index].pid)
    }

    public override func scrollWheel(with event: NSEvent) {
        scrollView.scrollWheel(with: event)
    }

    private func target(at windowPoint: NSPoint) -> Target? {
        let point = documentView.convert(windowPoint, from: nil)
        guard documentView.visibleRect.contains(point), let index = frames.firstIndex(where: { $0.contains(point) })
        else { return nil }
        guard tiles.indices.contains(index) else { return Target(tile: index) }
        return Target(tile: index, control: tiles[index].control(at: tiles[index].convert(point, from: documentView)))
    }

    /// The spoken description of the current selection, if any.
    public var selectionAnnouncement: String? {
        guard let selection, frames.indices.contains(selection) else { return frames.isEmpty ? emptyLabel.stringValue : nil }
        if let tab = search?.results.tab(at: selection) {
            return SelectionAnnouncement.text(for: tab, position: selection + 1, total: count)
        }
        let badge = DockBadge.places(badges, among: items)[selection]
        return SelectionAnnouncement.text(for: items[selection], badge: badge, position: selection + 1, total: count)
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
            tile.leaveDragsToSuperview()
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
        guard let selection, frames.indices.contains(selection) else {
            documentView.scroll(.zero)
            return
        }
        // The heading belongs to the first tab.
        let isFirstRow = selection == tiles.count && !sectionLabel.isHidden
        documentView.scrollToVisible(isFirstRow ? frames[selection].union(sectionLabel.frame) : frames[selection])
    }
}

extension NSView {
    /// This view and everything in it no longer takes part in drags, so that a drag over it reaches
    /// the view that contains it.
    func leaveDragsToSuperview(except kept: NSView? = nil) {
        guard self !== kept else { return }
        unregisterDraggedTypes()
        subviews.forEach { $0.leaveDragsToSuperview(except: kept) }
    }
}
