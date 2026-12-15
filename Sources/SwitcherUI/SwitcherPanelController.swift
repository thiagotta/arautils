import AppKit
import AraCore
import AraDesign
import SwitcherCore

/// A panel that floats above everything, joins every Space and never activates the app. It takes
/// the keyboard only for a search, so the window the user is working in is untouched until they
/// commit.
private final class PassivePanel: NSPanel {
    var takesKeyboard = false
    override var canBecomeKey: Bool { takesKeyboard }
    override var canBecomeMain: Bool { false }
}

/// Shows the switcher HUD.
@MainActor
public final class SwitcherPanelController: SwitcherPresenting {
    private let panel: PassivePanel
    private var content: SwitcherContentView
    private let icon: (Int32) -> NSImage?
    private var reduceTransparency: Bool
    /// The sizes to use from the next time the panel is shown.
    public var metrics = TileMetrics()
    private var shownMetrics = TileMetrics()
    private var pointerGate = PointerGate(origin: .zero)
    /// Whether a selection being shown came from the pointer.
    private var isPointerMoving = false
    private var clickMonitors: [Any] = []
    /// The screen this session started on.
    private var screen: NSScreen?
    /// Covers the space a shrinking panel gives up, so that a double click does not go through to
    /// the app behind it.
    private let shield: PassivePanel
    private var shieldTimer: Timer?
    private let keyboard = SearchKeyboard()
    /// The edge that stays while the results change, or nil when not searching.
    private var searchTop: CGFloat?
    private var focusTokens: [(NotificationCenter, NSObjectProtocol)] = []
    /// Counts the times the panel was shown.
    private var presentations = 0

    /// The pointer deliberately moved onto the tile at this index.
    public var onPointerMoved: ((Int) -> Void)?
    /// The tile at this index was clicked.
    public var onPointerActivated: ((Int) -> Void)?
    /// A window action was chosen on the tile at this index.
    public var onAction: ((WindowAction, Int) -> Void)?
    /// Files are being dragged over the panel: which apps open them?
    public var onFiles: (([URL], _ answer: @escaping @MainActor (Set<Int32>) -> Void) -> Void)?
    /// Files were dropped on the tile at this index. Returns whether they are opened.
    public var onDrop: (([URL], Int) -> Bool)?
    private var badges: [Int32: String] = [:]
    /// A mouse button went down outside the panel.
    public var onClickOutside: (() -> Void)?
    public var onSearchText: ((String) -> Void)?
    public var onMove: ((SwitcherMachine.Direction) -> Void)?
    /// ↑ (-1) or ↓ (+1) while searching.
    public var onMoveRows: ((Int) -> Void)?
    /// Return while searching.
    public var onConfirm: (() -> Void)?
    /// Escape while searching, or the keyboard went elsewhere.
    public var onCancel: (() -> Void)?
    /// The user wants to allow the browsers whose tabs are missing.
    public var onAllowTabs: (() -> Void)?

    public init(icon: @escaping (Int32) -> NSImage?) {
        self.icon = icon
        reduceTransparency = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        content = SwitcherContentView(icon: icon)
        panel = PassivePanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        shield = PassivePanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .transient]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        // The settings can be hidden with the app; the switcher must still appear.
        panel.canHide = false
        panel.animationBehavior = .none
        panel.isReleasedWhenClosed = false
        panel.isMovable = false
        panel.setAccessibilityRole(.popover)
        panel.setAccessibilityLabel("Window switcher")
        panel.contentView = content
        shield.level = panel.level
        shield.collectionBehavior = panel.collectionBehavior
        shield.isOpaque = false
        shield.backgroundColor = .clear
        shield.hasShadow = false
        shield.hidesOnDeactivate = false
        shield.canHide = false
        shield.animationBehavior = .none
        shield.isReleasedWhenClosed = false
        shield.setAccessibilityElement(false)
        // Set explicitly, because a clear window otherwise lets clicks through.
        shield.ignoresMouseEvents = false
        connectContent()
        watchScreenPresence()
    }

    // MARK: SwitcherPresenting

    public func present(items: [WindowSnapshot], selection: Int?, thumbnails: [WindowID: CGImage]?) {
        presentations += 1
        isOpen = true
        Log.switcher.notice("Showing \(items.count, privacy: .public) windows, \(thumbnails?.count ?? 0, privacy: .public) pictures ready")
        rebuildContentIfNeeded()
        pointerGate = PointerGate(origin: NSEvent.mouseLocation)
        screen = Self.targetScreen()
        content.ignoreClicks(until: 0)
        content.setArmed(true)
        content.setBadges(badges)
        show(items: items, selection: selection, thumbnails: thumbnails)
        startWatchingClicks()
    }

    public func setBadges(_ badges: [Int32: String]) {
        self.badges = badges
        content.setBadges(badges)
    }

    private func show(items: [WindowSnapshot], selection: Int?, thumbnails: [WindowID: CGImage]?) {
        // The display may have been unplugged since.
        if let current = screen, !NSScreen.screens.contains(current) { screen = Self.targetScreen() }
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let size = content.show(items: items, selection: selection, thumbnails: thumbnails, visibleSize: visible.size)
        let origin = NSPoint(
            x: (visible.midX - size.width / 2).rounded(), y: (visible.midY - size.height / 2).rounded()
        )
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        panel.invalidateShadow()
        panel.orderFrontRegardless()
        announce()
    }

    // MARK: Search

    /// For live checks.
    public var hasKeyboard: Bool { panel.isKeyWindow }

    /// For live checks: the panel's number with the WindowServer, and where a tile is on screen.
    public var windowNumber: Int { panel.windowNumber }
    public func screenPoint(ofTile index: Int) -> NSPoint? {
        guard content.currentItems.indices.contains(index) else { return nil }
        return panel.convertPoint(toScreen: content.center(ofTile: index))
    }

    /// Hands the panel a key press as if it had been typed. For live checks.
    public func type(_ event: CGEvent) {
        guard let typed = NSEvent(cgEvent: event), let key = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: typed.modifierFlags, timestamp: typed.timestamp,
            windowNumber: panel.windowNumber, context: nil, characters: typed.characters ?? "",
            charactersIgnoringModifiers: typed.charactersIgnoringModifiers ?? "", isARepeat: false, keyCode: typed.keyCode
        ) else { return }
        NSApp.sendEvent(key)
    }

    public func beginSearch(held: Modifiers, includesTabs: Bool) {
        isOpen = true
        let visible = screen?.visibleFrame ?? panel.frame
        let top = min(panel.frame.maxY + content.searchFieldSpace, visible.maxY)
        // Down to the margin a panel full of windows leaves, too.
        let bottom = visible.minY + visible.height * (1 - content.maximumHeightFraction) / 2
        searchTop = top
        resize(to: content.beginSearch(includesTabs: includesTabs, maximumHeight: top - bottom))

        panel.takesKeyboard = true
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(content.searchField.field)
        keyboard.start(in: panel, held: held)
        startWatchingFocus()
    }

    public func show(_ results: SearchResults, selection: Int?, afterRemoval: Bool) {
        guard searchTop != nil else { return }
        // Another tile may now be under the pointer, which did not ask for it.
        pointerGate = PointerGate(origin: NSEvent.mouseLocation)
        let before = panel.frame
        resize(to: content.show(results, selection: selection))
        if afterRemoval { absorbDoubleClick(in: before) }
        announce()
    }

    public func offerTabs(of browsers: [String]) {
        guard searchTop != nil else { return }
        resize(to: content.offerTabs(of: browsers))
        announce(SearchNoteView.text(for: browsers) + " You can allow them in AraUtils' settings.", .medium)
    }

    /// Keeps the top edge and the middle.
    private func resize(to size: CGSize) {
        guard let searchTop else { return }
        let origin = NSPoint(x: (panel.frame.midX - size.width / 2).rounded(), y: searchTop - size.height)
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        panel.invalidateShadow()
    }

    private func startWatchingFocus() {
        let lost: @Sendable (Notification) -> Void = { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.searchTop != nil else { return }
                self.onCancel?()
            }
        }
        let workspace = NSWorkspace.shared.notificationCenter
        focusTokens = [
            (.default, NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: panel, queue: .main, using: lost)),
            (workspace, workspace.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main, using: lost)),
        ]
    }

    private func stopWatchingFocus() {
        focusTokens.forEach { $0.0.removeObserver($0.1) }
        focusTokens = []
    }

    private func endSearch() {
        guard searchTop != nil else { return }
        searchTop = nil
        keyboard.stop()
        panel.makeFirstResponder(nil)
        panel.takesKeyboard = false
        content.endSearch()
    }

    private func handle(_ command: SearchFieldView.Command) {
        switch command {
        case .up: onMoveRows?(-1)
        case .down: onMoveRows?(1)
        case .next: onMove?(.forward)
        case .previous: onMove?(.backward)
        case .confirm: onConfirm?()
        case .cancel: onCancel?()
        }
    }

    public func select(_ index: Int) {
        // The keyboard is in charge again: a brush of the trackpad must not take the selection
        // away, least of all just before an action key.
        if !isPointerMoving { pointerGate = PointerGate(origin: NSEvent.mouseLocation) }
        content.select(index)
        announce()
    }

    public func remove(at index: Int, selection: Int?) {
        guard panel.isVisible else { return }
        var items = content.currentItems
        guard items.indices.contains(index) else { return }
        items.remove(at: index)
        // Another tile may now be under the pointer, which did not ask for it.
        pointerGate = PointerGate(origin: NSEvent.mouseLocation)
        let before = panel.frame
        show(items: items, selection: selection, thumbnails: content.currentThumbnails)
        absorbDoubleClick(in: before)
    }

    private func absorbDoubleClick(in frame: NSRect) {
        let interval = NSEvent.doubleClickInterval
        content.ignoreClicks(until: ProcessInfo.processInfo.systemUptime + interval)
        let covered = shield.isVisible ? frame.union(shield.frame) : frame
        guard covered.contains(NSEvent.mouseLocation) else { return }
        shield.setFrame(covered, display: false)
        shield.order(.below, relativeTo: panel.windowNumber)
        shieldTimer?.invalidate()
        let timer = Timer(timeInterval: interval, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.removeShield() }
        }
        RunLoop.main.add(timer, forMode: .common)
        shieldTimer = timer
    }

    private func removeShield() {
        shieldTimer?.invalidate()
        shieldTimer = nil
        shield.orderOut(nil)
    }

    public func setThumbnail(_ image: CGImage, for window: WindowID) {
        content.setThumbnail(image, for: window)
    }

    public func update(_ window: WindowSnapshot, at index: Int) {
        content.update(window, at: index)
        if index == content.currentSelection { announce() }
    }

    public func setArmed(_ isArmed: Bool) {
        content.setArmed(isArmed)
    }

    public func index(from index: Int, movingRows delta: Int) -> Int? {
        panel.isVisible ? content.index(from: index, movingRows: delta) : nil
    }

    public func dismiss() {
        isOpen = false
        guard panel.isVisible else {
            Log.switcher.notice("Closing, but the panel was not visible")
            return
        }
        // Giving the keyboard back is no reason to cancel what is ending already.
        stopWatchingFocus()
        panel.orderOut(nil)
        endSearch()
        removeShield()
        stopWatchingClicks()
        content.releaseThumbnails()
        makeSureItIsGone()
    }

    /// Twice during a drag the panel stayed on screen after closing, and it was not found out
    /// why. A moment later, ask the WindowServer; if the panel is still there, take it away again
    /// and say so in the log.
    private func makeSureItIsGone() {
        let presentation = presentations, number = CGWindowID(panel.windowNumber)
        let timer = Timer(timeInterval: 0.25, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.presentations == presentation else { return }
                let info = CGWindowListCopyWindowInfo(.optionIncludingWindow, number) as? [[String: Any]]
                let isOnScreen = info?.first?[kCGWindowIsOnscreen as String] as? Bool == true
                Log.switcher.notice("After closing: visible for AppKit \(self.panel.isVisible, privacy: .public), on screen \(isOnScreen, privacy: .public)")
                guard !self.panel.isVisible, isOnScreen else { return }
                Log.switcher.error("The switcher was still on screen after closing; taking it away again")
                self.panel.orderFrontRegardless()
                self.panel.orderOut(nil)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
    }

    /// Between showing and closing.
    private var isOpen = false
    private var presenceObserver: NSObjectProtocol?

    /// Whenever the panel comes on screen or goes, whatever the reason, the log says so. If it
    /// comes while closed, it is taken away.
    private func watchScreenPresence() {
        presenceObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didChangeOcclusionStateNotification, object: panel, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.presenceChanged() }
        }
    }

    private func presenceChanged() {
        let isOnScreen = panel.occlusionState.contains(.visible)
        Log.switcher.notice("Panel \(isOnScreen ? "on" : "off", privacy: .public) screen; open \(self.isOpen, privacy: .public), visible for AppKit \(self.panel.isVisible, privacy: .public)")
        guard isOnScreen, !isOpen else { return }
        Log.switcher.error("The switcher came on screen while closed; taking it away")
        panel.orderOut(nil)
    }

    // MARK: Private

    /// The screen that has keyboard focus, which is where the user is looking.
    private static func targetScreen() -> NSScreen? {
        NSScreen.main ?? NSScreen.screens.first
    }

    private func rebuildContentIfNeeded() {
        let reduce = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        guard reduce != reduceTransparency || metrics != shownMetrics else { return }
        reduceTransparency = reduce
        shownMetrics = metrics
        content = SwitcherContentView(metrics: metrics, icon: icon)
        panel.contentView = content
        connectContent()
    }

    private func connectContent() {
        content.onPointerMoved = { [weak self] index, point in
            guard let self, self.pointerGate.admits(point) else { return false }
            // Moved on purpose since a tile went, so the next click is a new one.
            self.content.ignoreClicks(until: 0)
            self.isPointerMoving = true
            defer { self.isPointerMoving = false }
            self.onPointerMoved?(index)
            return true
        }
        content.onAction = { [weak self] action, index in self?.onAction?(action, index) }
        content.onActivate = { [weak self] index in self?.onPointerActivated?(index) }
        content.onFiles = { [weak self] files, answer in self?.onFiles?(files, answer) }
        content.onDrop = { [weak self] files, index in self?.onDrop?(files, index) ?? false }
        content.onSearchText = { [weak self] text in self?.onSearchText?(text) }
        content.onAllowTabs = { [weak self] in self?.onAllowTabs?() }
        content.searchField.onCommand = { [weak self] command in self?.handle(command) }
    }

    /// Watches for clicks elsewhere, only while the panel is on screen. The clicks still reach
    /// whatever is under them.
    private func startWatchingClicks() {
        guard clickMonitors.isEmpty else { return }
        let buttons: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        let elsewhere = NSEvent.addGlobalMonitorForEvents(matching: buttons) { [weak self] event in
            let point = event.cgEvent?.location
            MainActor.assumeIsolated {
                guard let self else { return }
                // Input methods, accents and the keyboard on the screen have windows of their own,
                // which help typing. Whoever else takes the keyboard ends the search by that.
                if self.searchTop != nil, let point, Self.isOverlay(at: point) { return }
                self.onClickOutside?()
            }
        }
        // The global monitor does not see clicks on AraUtils' own windows.
        let ownWindows = NSEvent.addLocalMonitorForEvents(matching: buttons) { [weak self] event in
            let windowNumber = event.windowNumber
            MainActor.assumeIsolated {
                if let self, windowNumber != self.panel.windowNumber, windowNumber != self.shield.windowNumber { self.onClickOutside?() }
            }
            return event
        }
        clickMonitors = [elsewhere, ownWindows].compactMap { $0 }
    }

    /// Whether the window at this point floats above ordinary ones.
    private static func isOverlay(at point: CGPoint) -> Bool {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        return SearchClicks.isOverlay(at: point, windows: list.compactMap { window in
            guard let bounds = window[kCGWindowBounds as String] as? NSDictionary, let frame = CGRect(dictionaryRepresentation: bounds) else { return nil }
            return (frame, window[kCGWindowLayer as String] as? Int ?? 0, window[kCGWindowAlpha as String] as? Double ?? 1)
        })
    }

    private func stopWatchingClicks() {
        clickMonitors.forEach(NSEvent.removeMonitor)
        clickMonitors = []
    }

    /// The tiles never have keyboard focus, so VoiceOver would otherwise say nothing while the user cycles.
    private func announce() {
        if let text = content.selectionAnnouncement { announce(text, .high) }
    }

    private func announce(_ text: String, _ priority: NSAccessibilityPriorityLevel) {
        guard NSWorkspace.shared.isVoiceOverEnabled else { return }
        NSAccessibility.post(
            element: NSApp as Any, notification: .announcementRequested,
            userInfo: [.announcement: text, .priority: priority.rawValue]
        )
    }
}
