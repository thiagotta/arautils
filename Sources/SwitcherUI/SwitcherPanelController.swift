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
    }

    // MARK: SwitcherPresenting

    public func present(items: [WindowSnapshot], selection: Int?) {
        rebuildContentIfAccessibilityChanged()
        let visible = Self.targetScreen()?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let size = content.show(items: items, selection: selection, visibleSize: visible.size)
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
        present(items: items, selection: selection)
    }

    public func dismiss() {
        guard panel.isVisible else { return }
        panel.orderOut(nil)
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
