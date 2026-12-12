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
    private var pointerGate = PointerGate(origin: .zero)
    private var clickMonitors: [Any] = []

    /// The pointer deliberately moved onto the tile at this index.
    public var onPointerMoved: ((Int) -> Void)?
    /// The tile at this index was clicked.
    public var onPointerActivated: ((Int) -> Void)?
    /// A mouse button went down outside the panel.
    public var onClickOutside: (() -> Void)?

    public init(icon: @escaping (Int32) -> NSImage?) {
        self.icon = icon
        reduceTransparency = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        content = SwitcherContentView(icon: icon)
        panel = PassivePanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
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
        connectContent()
    }

    // MARK: SwitcherPresenting

    public func present(items: [WindowSnapshot], selection: Int?, thumbnails: [WindowID: CGImage]?) {
        rebuildContentIfAccessibilityChanged()
        pointerGate = PointerGate(origin: NSEvent.mouseLocation)
        show(items: items, selection: selection, thumbnails: thumbnails)
        startWatchingClicks()
    }

    private func show(items: [WindowSnapshot], selection: Int?, thumbnails: [WindowID: CGImage]?) {
        let visible = Self.targetScreen()?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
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
        content.select(index)
        announce()
    }

    public func remove(at index: Int, selection: Int?) {
        guard panel.isVisible else { return }
        var items = content.currentItems
        guard items.indices.contains(index) else { return }
        items.remove(at: index)
        show(items: items, selection: selection, thumbnails: content.currentThumbnails)
    }

    public func setThumbnail(_ image: CGImage, for window: WindowID) {
        content.setThumbnail(image, for: window)
    }

    public func index(from index: Int, movingRows delta: Int) -> Int? {
        panel.isVisible ? content.index(from: index, movingRows: delta) : nil
    }

    public func dismiss() {
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        stopWatchingClicks()
        content.releaseThumbnails()
    }

    // MARK: Private

    /// The screen that has keyboard focus, which is where the user is looking.
    private static func targetScreen() -> NSScreen? {
        NSScreen.main ?? NSScreen.screens.first
    }

    private func rebuildContentIfAccessibilityChanged() {
        let reduce = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        guard reduce != reduceTransparency else { return }
        reduceTransparency = reduce
        content = SwitcherContentView(icon: icon)
        panel.contentView = content
        connectContent()
    }

    private func connectContent() {
        content.onPointerMoved = { [weak self] index, point in
            guard let self, self.pointerGate.admits(point) else { return }
            self.onPointerMoved?(index)
        }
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
                if let self, windowNumber != self.panel.windowNumber { self.onClickOutside?() }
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
