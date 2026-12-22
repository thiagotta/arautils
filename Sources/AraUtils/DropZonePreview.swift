import AppKit
import AraDesign

/// Where a window dragged with ⇧ will go: one panel, shown and moved without animation, that never
/// takes the pointer or the keyboard.
@MainActor
final class DropZonePreview {
    private lazy var panel: NSPanel = {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.contentView = DropZoneView()
        return panel
    }()

    /// The frame shown, in AppKit's screen coordinates; nil when hidden.
    private(set) var shown: CGRect?

    /// Makes the panel ahead of the first drag, which should not pay for it.
    func prepare() { _ = panel }

    func show(_ frame: CGRect) {
        guard frame != shown else { return }
        shown = frame
        panel.setFrame(frame, display: true, animate: false)
        panel.contentView?.needsDisplay = true
        panel.orderFrontRegardless()
    }

    func hide() {
        guard shown != nil else { return }
        shown = nil
        panel.orderOut(nil)
    }

    /// For snapshots: the view as it draws.
    static func view(size: CGSize) -> NSView { DropZoneView(frame: NSRect(origin: .zero, size: size)) }
}

private final class DropZoneView: NSView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func draw(_ dirtyRect: NSRect) {
        let width: CGFloat = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast ? 3 : 2
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: width / 2, dy: width / 2), xRadius: Tokens.Radius.tile, yRadius: Tokens.Radius.tile)
        Tokens.Color.dropZoneFill.setFill()
        shape.fill()
        Tokens.Color.dropZoneEdge.setStroke()
        shape.lineWidth = width
        shape.stroke()
    }
}
