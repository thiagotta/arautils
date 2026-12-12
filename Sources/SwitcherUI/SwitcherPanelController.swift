import AppKit
import AraCore
import AraDesign
import SwitcherCore

/// A panel that floats above everything, joins every Space and never takes keyboard focus or
/// activates the app, so the window the user is working in is untouched until they commit.
private final class PassivePanel: NSPanel {
    override var canBecomeKey: Bool { false }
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

    /// The pointer deliberately moved onto the tile at this index.
    public var onPointerMoved: ((Int) -> Void)?
    /// The tile at this index was clicked.
    public var onPointerActivated: ((Int) -> Void)?
    /// A window action was chosen on the tile at this index.
    public var onAction: ((WindowAction, Int) -> Void)?
    /// A mouse button went down outside the panel.
    public var onClickOutside: (() -> Void)?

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
        shield.animationBehavior = .none
        shield.isReleasedWhenClosed = false
        shield.setAccessibilityElement(false)
        // Set explicitly, because a clear window otherwise lets clicks through.
        shield.ignoresMouseEvents = false
        connectContent()
    }

    // MARK: SwitcherPresenting

    public func present(items: [WindowSnapshot], selection: Int?, thumbnails: [WindowID: CGImage]?) {
        rebuildContentIfNeeded()
        pointerGate = PointerGate(origin: NSEvent.mouseLocation)
        screen = Self.targetScreen()
        content.ignoreClicks(until: 0)
        content.setArmed(true)
        show(items: items, selection: selection, thumbnails: thumbnails)
        startWatchingClicks()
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
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        removeShield()
        stopWatchingClicks()
        content.releaseThumbnails()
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
    }

    /// Watches for clicks elsewhere, only while the panel is on screen. The clicks still reach
    /// whatever is under them.
    private func startWatchingClicks() {
        guard clickMonitors.isEmpty else { return }
        let buttons: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        let elsewhere = NSEvent.addGlobalMonitorForEvents(matching: buttons) { [weak self] _ in
            MainActor.assumeIsolated { self?.onClickOutside?() }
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

    private func stopWatchingClicks() {
        clickMonitors.forEach(NSEvent.removeMonitor)
        clickMonitors = []
    }

    /// The panel is never key, so VoiceOver would otherwise say nothing while the user cycles.
    private func announce() {
        guard NSWorkspace.shared.isVoiceOverEnabled, let text = content.selectionAnnouncement else { return }
        NSAccessibility.post(
            element: NSApp as Any, notification: .announcementRequested,
            userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue]
        )
    }
}
