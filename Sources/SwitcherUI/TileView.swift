import AppKit
import AraDesign
import SwitcherCore

/// One window in the switcher: a slot showing the window's thumbnail or, without one, its app
/// icon; a state badge; and a label row with a small icon and the title.
@MainActor
final class TileView: NSView {
    private let slot = NSView()
    private let slotIcon = NSImageView()
    private let thumbnailView = ThumbnailView()
    private let badge = BadgeView()
    private let labelIcon = NSImageView()
    private let label = NSTextField(labelWithString: "")
    private var slotHeight: CGFloat = 112

    /// Called when assistive technology presses the tile.
    var onPress: (() -> Void)?

    /// The window's picture. Setting it replaces the large icon without moving anything.
    var thumbnail: CGImage? {
        didSet {
            guard thumbnail !== oldValue else { return }
            thumbnailView.image = thumbnail
            thumbnailView.isHidden = thumbnail == nil
            slotIcon.isHidden = thumbnail != nil
            layoutThumbnail()
        }
    }

    var isSelected = false {
        didSet { if isSelected != oldValue { needsDisplay = true } }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = Tokens.Radius.tile
        // Circular: a border on a continuous corner shows notches where the curve meets the edge.
        layer?.cornerCurve = .circular

        slot.wantsLayer = true
        slot.layer?.cornerRadius = Tokens.Radius.thumb
        slot.layer?.cornerCurve = .continuous
        addSubview(slot)

        slotIcon.imageScaling = .scaleProportionallyUpOrDown
        slot.addSubview(slotIcon)
        thumbnailView.isHidden = true
        slot.addSubview(thumbnailView)
        slot.addSubview(badge)

        labelIcon.imageScaling = .scaleProportionallyUpOrDown
        addSubview(labelIcon)

        label.font = Tokens.Typeface.tileTitle
        label.textColor = .labelColor
        label.lineBreakMode = .byTruncatingTail
        label.maximumNumberOfLines = 1
        label.cell?.usesSingleLineMode = true
        addSubview(label)

        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var isFlipped: Bool { true }
    override var wantsUpdateLayer: Bool { true }

    override func accessibilityPerformPress() -> Bool {
        guard let onPress else { return false }
        onPress()
        return true
    }

    func configure(window: WindowSnapshot, icon: NSImage?, thumbnail: CGImage?, slotHeight: CGFloat, position: Int, total: Int) {
        self.slotHeight = slotHeight
        self.thumbnail = thumbnail
        slotIcon.image = icon
        labelIcon.image = icon
        label.stringValue = window.displayTitle
        badge.state = window.state
        toolTip = window.displayTitle == window.appName ? window.appName : "\(window.appName) — \(window.displayTitle)"
        setAccessibilityLabel(SelectionAnnouncement.text(for: window, position: position, total: total))
        needsLayout = true
    }

    override func layout() {
        super.layout()
        let pad = Tokens.Space.sm
        slot.frame = NSRect(x: pad, y: pad, width: bounds.width - 2 * pad, height: slotHeight)

        let iconSide = Self.iconSide(forSlotHeight: slotHeight)
        slotIcon.frame = NSRect(
            x: ((slot.bounds.width - iconSide) / 2).rounded(), y: ((slot.bounds.height - iconSide) / 2).rounded(),
            width: iconSide, height: iconSide
        )
        layoutThumbnail()
        // The slot is not flipped, so "top-leading" is measured from its top edge.
        badge.frame = NSRect(x: 6, y: slot.bounds.height - 6 - BadgeView.side, width: BadgeView.side, height: BadgeView.side)

        let rowY = slot.frame.maxY + Tokens.Space.sm
        let rowHeight: CGFloat = 20
        labelIcon.frame = NSRect(x: pad, y: rowY + 2, width: 16, height: 16)
        let labelX = labelIcon.frame.maxX + 6
        let textHeight = ceil(label.intrinsicContentSize.height)
        label.frame = NSRect(
            x: labelX, y: rowY + ((rowHeight - textHeight) / 2).rounded(),
            width: max(0, bounds.width - labelX - pad), height: textHeight
        )
    }

    private func layoutThumbnail() {
        guard let thumbnail else { return }
        thumbnailView.frame = Self.fit(
            CGSize(width: thumbnail.width, height: thumbnail.height), in: slot.bounds.size
        )
    }

    /// Centres an image in a slot, scaled to fit: never cropped, never stretched.
    static func fit(_ image: CGSize, in slot: CGSize) -> CGRect {
        guard image.width > 0, image.height > 0 else { return CGRect(origin: .zero, size: slot) }
        let scale = min(slot.width / image.width, slot.height / image.height)
        let size = CGSize(width: (image.width * scale).rounded(), height: (image.height * scale).rounded())
        return CGRect(
            x: ((slot.width - size.width) / 2).rounded(), y: ((slot.height - size.height) / 2).rounded(),
            width: size.width, height: size.height
        )
    }

    override func updateLayer() {
        guard let layer else { return }
        withoutAnimation {
            layer.backgroundColor = isSelected ? Tokens.Color.selectionFill.cgColor : NSColor.clear.cgColor
            layer.borderColor = Tokens.Color.selectionRing.cgColor
            layer.borderWidth = isSelected ? Tokens.selectionRingWidth : 0
            slot.layer?.backgroundColor = Tokens.Color.placeholderFill.cgColor
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    /// The app icon fills 56% of the slot, snapped to a size icons are drawn crisply at.
    static func iconSide(forSlotHeight height: CGFloat) -> CGFloat {
        let ideal = height * 0.56
        return [64, 48, 40, 32].first { CGFloat($0) <= ideal + 2 }.map { CGFloat($0) } ?? 32
    }
}

/// A window's picture with rounded corners and a hairline edge.
@MainActor
private final class ThumbnailView: NSView {
    var image: CGImage? {
        didSet { needsDisplay = true }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = Tokens.Radius.thumb
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        guard let layer else { return }
        withoutAnimation {
            layer.contents = image
            layer.contentsGravity = .resize
            layer.minificationFilter = .trilinear
            layer.borderColor = Tokens.Color.thumbnailOutline.cgColor
            layer.borderWidth = 1 / max(1, window?.backingScaleFactor ?? 2)
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
}

/// A small circular marker for a window that is minimised, hidden or full screen.
@MainActor
final class BadgeView: NSView {
    static let side: CGFloat = 18
    private let symbol = NSImageView()

    var state: WindowSnapshot.State? {
        didSet { apply() }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = Self.side / 2
        symbol.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 9, weight: .bold)
        symbol.contentTintColor = .white
        symbol.imageScaling = .scaleNone
        symbol.frame = NSRect(x: 0, y: 0, width: Self.side, height: Self.side)
        addSubview(symbol)
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.backgroundColor = Tokens.Color.badgeFill.cgColor
        layer?.borderColor = Tokens.Color.badgeOutline.cgColor
        layer?.borderWidth = 1 / max(1, window?.backingScaleFactor ?? 2)
    }

    private func apply() {
        guard let state else {
            isHidden = true
            return
        }
        let (name, description): (String, String) = switch state {
        case .minimized: ("minus", "Minimized")
        case .hidden: ("eye.slash", "Hidden")
        case .fullscreen: ("arrow.up.left.and.arrow.down.right", "Full screen")
        }
        symbol.image = NSImage(systemSymbolName: name, accessibilityDescription: description)
        toolTip = description
        isHidden = false
    }
}
