import AppKit

/// Design tokens. Values mirror docs/design/design-system.md; change both together.
public enum Tokens {
    public enum Space {
        public static let xs: CGFloat = 4
        public static let sm: CGFloat = 8
        public static let md: CGFloat = 12
        public static let lg: CGFloat = 16
        public static let xl: CGFloat = 24
    }

    public enum Radius {
        public static let panel: CGFloat = 28
        public static let tile: CGFloat = 12
        public static let thumb: CGFloat = 6
    }

    public enum Typeface {
        public static var tileTitle: NSFont { .systemFont(ofSize: 12, weight: .medium) }
        public static var desktopNumber: NSFont { .monospacedDigitSystemFont(ofSize: 11, weight: .bold) }
        /// The number of new items of an app.
        public static var count: NSFont { .monospacedDigitSystemFont(ofSize: 10, weight: .semibold) }
        /// The address under a tab's title, and notes.
        public static var caption: NSFont { .systemFont(ofSize: 11, weight: .regular) }
        /// The size of a selection.
        public static var measure: NSFont { .monospacedDigitSystemFont(ofSize: 11, weight: .medium) }
        public static var section: NSFont { .systemFont(ofSize: 11, weight: .semibold) }
        public static var search: NSFont { .systemFont(ofSize: 17, weight: .regular) }
        public static var empty: NSFont { .systemFont(ofSize: 13, weight: .regular) }
    }

    public enum Color {
        public static var selectionFill: NSColor { .controlAccentColor.withAlphaComponent(0.22) }
        public static var selectionRing: NSColor { .controlAccentColor }
        /// The selection after an action, when releasing the hold modifier will not switch to it.
        public static var restingFill: NSColor { .labelColor.withAlphaComponent(0.10) }
        public static var restingRing: NSColor { .secondaryLabelColor }
        /// Hover controls use the colours of a window's own buttons.
        public static var controlClose: NSColor { .systemRed }
        public static var controlMinimize: NSColor { .systemYellow }
        public static var controlFullscreen: NSColor { .systemGreen }
        public static var controlSymbol: NSColor { NSColor(white: 0, alpha: 0.7) }
        public static var fieldFill: NSColor { .labelColor.withAlphaComponent(0.08) }
        public static var placeholderFill: NSColor { .labelColor.withAlphaComponent(0.06) }
        /// The same in light and dark: badges sit on window pictures, whose colours follow the
        /// window rather than the system appearance.
        public static var badgeFill: NSColor { NSColor(white: 0, alpha: 0.65) }
        public static var badgeOutline: NSColor { NSColor(white: 1, alpha: 0.5) }
        /// The blue of the app icon.
        public static var brand: NSColor { NSColor(srgbRed: 0x27 / 255, green: 0x48 / 255, blue: 0xC4 / 255, alpha: 1) }
        public static var desktopFill: NSColor { brand }
        /// The badge an app has in the Dock.
        public static var countFill: NSColor { .systemRed }
        /// Over the frozen screen while an area is chosen. The same in light and dark, as it lies on
        /// the user's own screen.
        public static var captureDim: NSColor { NSColor(white: 0, alpha: 0.25) }
        public static var captureEdge: NSColor { .white }
        public static var captureEdgeOutline: NSColor { .black }
        /// The editor's checkerboard for room that is clear in the result: light in both appearances,
        /// so every mark colour shows over it.
        public static var editorClearA: NSColor { NSColor(white: 1, alpha: 1) }
        public static var editorClearB: NSColor { NSColor(white: 0.88, alpha: 1) }
        /// Between the pixels in the magnifier.
        public static var captureGrid: NSColor { NSColor(white: 0, alpha: 0.15) }
        /// Where a window dragged with ⇧ will go.
        public static var dropZoneFill: NSColor { NSColor.controlAccentColor.withAlphaComponent(0.2) }
        public static var dropZoneEdge: NSColor { .controlAccentColor }
        /// Edge of a window thumbnail, so a white window does not dissolve into a light panel.
        public static var thumbnailOutline: NSColor { .separatorColor }
    }

    /// Sizes on the capture overlay.
    public enum Capture {
        /// Pixels across the magnifier; odd, so that one is in the middle.
        public static let magnifierPixels = 15
        /// Points per pixel in the magnifier.
        public static let magnifierZoom: CGFloat = 8
        public static var magnifierSize: CGFloat { CGFloat(magnifierPixels) * magnifierZoom }
        /// The squares at the corners and sides of a selection that is adjusted.
        public static let handleSize: CGFloat = 8
    }

    /// How the editor's marks look, the same on screen and in the result.
    public enum Marks {
        /// Black over the capture outside spotlights.
        public static let spotlightDim: CGFloat = 0.5
        /// The highlighter's band, multiplied into the picture.
        public static let highlighterAlpha: CGFloat = 0.45
        /// A pixelated block's side, in points.
        public static let pixelBlock: CGFloat = 12
    }

    public enum Motion {
        /// Delay before the switcher appears, measured from the key press.
        public static let showDelay: TimeInterval = 0.1
        /// How long the picture of a capture stays in the corner.
        public static let thumbnail: TimeInterval = 5
        /// How long it stays after the pointer left it.
        public static let afterHover: TimeInterval = 2
        /// How long a problem stays, which takes longer to read.
        public static let problem: TimeInterval = 5
    }

    /// Selection ring width, thicker when the user asks for more contrast.
    @MainActor public static var selectionRingWidth: CGFloat {
        NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast ? 3 : 2
    }

    /// Width of the edge of a captured area, likewise.
    @MainActor public static var captureEdgeWidth: CGFloat {
        NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast ? 2 : 1
    }
}

/// The background of a floating HUD: Liquid Glass, or an opaque surface when the user has asked
/// for reduced transparency (or when rendering offscreen, where glass cannot draw).
@MainActor
public final class HUDBackgroundView: NSView {
    public enum Style { case glass, opaque }

    public let style: Style
    /// Add HUD content here.
    public let contentView = NSView()
    private var glass: NSGlassEffectView?

    public init(style: Style? = nil, cornerRadius: CGFloat = Tokens.Radius.panel) {
        self.style = style ?? (NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency ? .opaque : .glass)
        super.init(frame: .zero)
        wantsLayer = true
        contentView.frame = bounds
        contentView.autoresizingMask = [.width, .height]

        switch self.style {
        case .glass:
            let glass = NSGlassEffectView(frame: bounds)
            glass.autoresizingMask = [.width, .height]
            glass.cornerRadius = cornerRadius
            glass.contentView = contentView
            addSubview(glass)
            self.glass = glass
        case .opaque:
            layer?.cornerRadius = cornerRadius
            layer?.cornerCurve = .continuous
            layer?.masksToBounds = true
            addSubview(contentView)
        }
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public override var wantsUpdateLayer: Bool { true }

    public override func updateLayer() {
        guard style == .opaque, let layer else { return }
        layer.backgroundColor = NSColor.windowBackgroundColor.cgColor
        layer.borderColor = NSColor.separatorColor.cgColor
        layer.borderWidth = 1 / max(1, window?.backingScaleFactor ?? 2)
    }
}

/// Runs a block with implicit Core Animation animations switched off.
@MainActor
public func withoutAnimation(_ body: () -> Void) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    body()
    CATransaction.commit()
}
