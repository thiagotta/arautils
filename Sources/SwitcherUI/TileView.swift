import AppKit
import AraDesign
import SwitcherCore

/// One window in the switcher.
///
/// With pictures on: the window's thumbnail, or a faint placeholder until there is one; the app's
/// icon over its bottom-left corner; and the title beside the icon. With pictures off: the icon in
/// the middle of the slot and the title below. A state badge and the desktop sit at the top.
/// An app without windows looks the same either way: its icon in the middle and its name below.
@MainActor
final class TileView: NSView {
    private let slot = NSView()
    private let slotIcon = NSImageView()
    private let placeholder = NSImageView()
    private let thumbnailView = ThumbnailView()
    private let badge = BadgeView()
    let desktopBadge = DesktopBadgeView()
    private let controls = WindowControlsView()
    let countBadge = CountBadgeView()
    let cornerIcon = NSImageView()
    let label = NSTextField(labelWithString: "")
    private var slotHeight: CGFloat = 112
    /// What a search found in the title.
    private var highlighted: (title: String, ranges: [Range<String.Index>])?

    /// Called when assistive technology presses the tile.
    var onPress: (() -> Void)?
    /// Called when assistive technology chooses one of the tile's actions.
    var onAction: ((WindowAction) -> Void)?

    /// The window's picture. Setting it replaces the placeholder without moving anything.
    var thumbnail: CGImage? {
        didSet {
            guard thumbnail !== oldValue else { return }
            thumbnailView.image = thumbnail
            thumbnailView.isHidden = thumbnail == nil
            showPlaceholder()
            layoutThumbnail()
        }
    }

    /// Whether windows are shown with pictures at all.
    private var showsPictures = false

    /// Whether this stands for an app without windows.
    private var isApp = false

    private var iconIsInCorner: Bool { showsPictures && !isApp }

    private func showPlaceholder() {
        slotIcon.isHidden = iconIsInCorner
        cornerIcon.isHidden = !iconIsInCorner
        placeholder.isHidden = !iconIsInCorner || thumbnail != nil
    }

    var isSelected = false {
        didSet { if isSelected != oldValue { needsDisplay = true } }
    }

    /// Whether releasing the hold modifier will switch to this tile when it is selected.
    var isArmed = true {
        didSet { if isArmed != oldValue { needsDisplay = true } }
    }

    /// Close, minimise and full-screen buttons, shown in place of the state badge.
    var showsControls = false {
        didSet {
            guard showsControls != oldValue else { return }
            showControls()
        }
    }

    private func showControls() {
        let isShowing = showsControls && !isApp
        controls.isHidden = !isShowing
        badge.alphaValue = isShowing ? 0 : 1
        needsLayout = true
    }

    /// The button at a point in the tile's coordinates, if the buttons are showing.
    func control(at point: NSPoint) -> WindowAction? {
        showsControls && !isApp ? controls.action(at: controls.convert(point, from: self)) : nil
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
        placeholder.image = NSImage(systemSymbolName: "macwindow", accessibilityDescription: nil)
        placeholder.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 28, weight: .light)
        placeholder.contentTintColor = .tertiaryLabelColor
        placeholder.imageScaling = .scaleNone
        slot.addSubview(placeholder)
        thumbnailView.isHidden = true
        slot.addSubview(thumbnailView)
        slot.addSubview(badge)
        slot.addSubview(desktopBadge)
        controls.isHidden = true
        slot.addSubview(controls)

        cornerIcon.imageScaling = .scaleProportionallyUpOrDown
        addSubview(cornerIcon)
        addSubview(countBadge)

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

    func configure(
        window: WindowSnapshot, icon: NSImage?, showsPictures: Bool, thumbnail: CGImage?, slotHeight: CGFloat,
        position: Int, total: Int, count: String? = nil, caption: (text: String, ranges: [Range<String.Index>])? = nil
    ) {
        isApp = window.isApp
        showControls()
        self.slotHeight = slotHeight
        self.showsPictures = showsPictures
        self.thumbnail = thumbnail
        showPlaceholder()
        slotIcon.image = icon
        cornerIcon.image = icon
        highlighted = caption.flatMap { $0.ranges.isEmpty ? nil : ($0.text, $0.ranges) }
        label.stringValue = window.displayTitle
        label.textColor = isApp ? .secondaryLabelColor : .labelColor
        desktopBadge.desktop = window.otherDesktop
        toolTip = window.displayTitle == window.appName ? window.appName : "\(window.appName) — \(window.displayTitle)"
        showState(of: window, position: position, total: total, count: count)
    }

    /// Updates what depends on the window's state, which can change while the tile is on screen.
    /// - Parameter count: the badge of the app in the Dock.
    func showState(of window: WindowSnapshot, position: Int, total: Int, count: String? = nil) {
        badge.state = window.state
        countBadge.text = count.map(DockBadge.short)
        controls.target = window
        setAccessibilityLabel(SelectionAnnouncement.text(for: window, badge: count, position: position, total: total))
        setAccessibilityCustomActions(WindowAction.available(for: window).map { action in
            NSAccessibilityCustomAction(name: action.title(for: window)) { [weak self] in
                MainActor.assumeIsolated { self?.onAction?(action) }
                return true
            }
        })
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
        placeholder.frame = slot.bounds
        layoutThumbnail()
        // The slot is not flipped, so "top-leading" is measured from its top edge.
        badge.frame = NSRect(x: 6, y: slot.bounds.height - 6 - BadgeView.side, width: BadgeView.side, height: BadgeView.side)
        controls.frame = NSRect(
            x: 6, y: badge.frame.minY, width: WindowControlsView.width, height: BadgeView.side
        )
        let leading = !controls.isHidden ? WindowControlsView.width : badge.isHidden ? 0 : BadgeView.side
        let room = slot.bounds.width - 12 - (leading > 0 ? leading + Tokens.Space.xs : 0)
        let width = desktopBadge.width
        desktopBadge.alphaValue = width <= room ? 1 : 0
        desktopBadge.frame = NSRect(
            x: slot.bounds.width - 6 - width, y: badge.frame.maxY - DesktopBadgeView.height, width: width, height: DesktopBadgeView.height
        )

        let rowY = slot.frame.maxY + Tokens.Space.sm
        let rowHeight: CGFloat = 20
        let cornerSide = Self.cornerIconSide(forSlotHeight: slotHeight)
        // Icons have a transparent margin, so this lines up with the slot's edge and the text.
        cornerIcon.frame = NSRect(x: pad - 2, y: rowY + rowHeight + 2 - cornerSide, width: cornerSide, height: cornerSide)
        let labelX = iconIsInCorner ? cornerIcon.frame.maxX + Tokens.Space.xs : pad
        // The slot is not flipped and the tile is; the icon is in the middle, so that is the same.
        let icon = iconIsInCorner ? cornerIcon.frame : slotIcon.frame.offsetBy(dx: pad, dy: pad)
        // It grows over the icon, so that it never reaches the title.
        countBadge.frame = NSRect(
            x: icon.maxX + 4 - countBadge.width, y: icon.minY - 4, width: countBadge.width, height: CountBadgeView.height
        )
        let textHeight = ceil(label.intrinsicContentSize.height)
        label.frame = NSRect(
            x: labelX, y: rowY + ((rowHeight - textHeight) / 2).rounded(),
            width: max(0, bounds.width - labelX - pad), height: textHeight
        )
        if let highlighted {
            label.attributedStringValue = Highlight.text(
                highlighted.title, highlighted.ranges, font: Tokens.Typeface.tileTitle, width: label.frame.width - 4
            )
        }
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
            let fill = isArmed ? Tokens.Color.selectionFill : Tokens.Color.restingFill
            layer.backgroundColor = isSelected ? fill.cgColor : NSColor.clear.cgColor
            layer.borderColor = (isArmed ? Tokens.Color.selectionRing : Tokens.Color.restingRing).cgColor
            layer.borderWidth = isSelected ? Tokens.selectionRingWidth : 0
            slot.layer?.backgroundColor = Tokens.Color.placeholderFill.cgColor
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    /// The icon over the corner of the picture is 40% as tall, so it stands out and hides little.
    static func cornerIconSide(forSlotHeight height: CGFloat) -> CGFloat { (height * 0.4 / 2).rounded() * 2 }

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

/// The badge an app has in the Dock: a red capsule with a number or a few characters.
@MainActor
final class CountBadgeView: NSView {
    static let height: CGFloat = 16

    /// What it says, or nil to show nothing.
    var text: String? {
        didSet {
            isHidden = text == nil
            if text != oldValue { needsDisplay = true }
        }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private var label: NSAttributedString {
        NSAttributedString(string: text ?? "", attributes: [.font: Tokens.Typeface.count, .foregroundColor: NSColor.white])
    }

    var width: CGFloat { text == nil ? 0 : max(Self.height, ceil(label.size().width) + 8) }

    override func draw(_ dirtyRect: NSRect) {
        guard text != nil else { return }
        let area = bounds.insetBy(dx: 0.5, dy: 0.5)
        let shape = NSBezierPath(roundedRect: area, xRadius: area.height / 2, yRadius: area.height / 2)
        Tokens.Color.countFill.setFill()
        shape.fill()
        Tokens.Color.badgeOutline.setStroke()
        shape.lineWidth = 1
        shape.stroke()
        let size = label.size()
        label.draw(at: NSPoint(x: area.midX - size.width / 2, y: area.midY - size.height / 2))
    }
}

/// A small screen with the number of the desktop a window is on.
@MainActor
final class DesktopBadgeView: NSView {
    static let height: CGFloat = 20
    private static let screenHeight: CGFloat = 15

    /// The desktop's number, or nil to show nothing.
    var desktop: Int? {
        didSet {
            isHidden = desktop == nil
            toolTip = desktop.map { "Desktop \($0)" }
            if desktop != oldValue { needsDisplay = true }
        }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private var number: NSAttributedString {
        NSAttributedString(string: desktop.map(String.init) ?? "", attributes: [
            .font: Tokens.Typeface.desktopNumber, .foregroundColor: NSColor.white,
        ])
    }

    /// Wide enough to look like a screen, and for the number.
    var width: CGFloat { desktop == nil ? 0 : max(23, ceil(number.size().width) + 10) }

    override func draw(_ dirtyRect: NSRect) {
        guard desktop != nil else { return }
        // Room for the outline.
        let area = bounds.insetBy(dx: 0.5, dy: 0.5)
        let screen = NSRect(x: area.minX, y: area.maxY - Self.screenHeight, width: area.width, height: Self.screenHeight)
        let shape = NSBezierPath(roundedRect: screen, xRadius: 3.5, yRadius: 3.5)
        shape.appendRect(NSRect(x: area.midX - 2, y: area.minY + 1, width: 4, height: screen.minY - area.minY))
        shape.append(NSBezierPath(roundedRect: NSRect(x: area.midX - 5, y: area.minY, width: 10, height: 2), xRadius: 1, yRadius: 1))
        // The outline goes first, so that the fill hides it where the parts meet.
        Tokens.Color.badgeOutline.setStroke()
        shape.lineWidth = 1
        shape.stroke()
        Tokens.Color.desktopFill.setFill()
        shape.fill()
        let size = number.size()
        number.draw(at: NSPoint(x: screen.midX - size.width / 2, y: screen.midY - size.height / 2))
    }
}

/// Close, minimise and full-screen buttons, in the order and colours of a window's own.
@MainActor
final class WindowControlsView: NSView {
    static let actions: [WindowAction] = [.close, .minimize, .fullscreen]
    static let gap = Tokens.Space.xs
    static let width = CGFloat(actions.count) * BadgeView.side + CGFloat(actions.count - 1) * gap

    private let buttons: [NSImageView]

    /// The window the buttons act on; its state decides their symbols.
    var target: WindowSnapshot? {
        didSet { if target != oldValue { updateSymbols() } }
    }

    override init(frame: NSRect) {
        buttons = Self.actions.map { _ in NSImageView() }
        super.init(frame: frame)
        for (index, button) in buttons.enumerated() {
            button.wantsLayer = true
            button.layer?.cornerRadius = BadgeView.side / 2
            button.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 9, weight: .bold)
            button.contentTintColor = Tokens.Color.controlSymbol
            button.imageScaling = .scaleNone
            button.frame = Self.frame(of: index)
            // The tile offers the same actions to assistive technology itself.
            button.setAccessibilityElement(false)
            addSubview(button)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private static func frame(of index: Int) -> NSRect {
        NSRect(x: CGFloat(index) * (BadgeView.side + gap), y: 0, width: BadgeView.side, height: BadgeView.side)
    }

    /// The gaps belong to the buttons beside them, so a near miss does not switch windows.
    func action(at point: NSPoint) -> WindowAction? {
        guard bounds.insetBy(dx: -Self.gap / 2, dy: -Self.gap / 2).contains(point) else { return nil }
        let index = Int((point.x + Self.gap / 2) / (BadgeView.side + Self.gap))
        return Self.actions[min(max(index, 0), Self.actions.count - 1)]
    }

    private func updateSymbols() {
        guard let target else { return }
        for (action, button) in zip(Self.actions, buttons) {
            let symbol = switch action {
            case .minimize: target.isMinimized ? "plus" : "minus"
            case .fullscreen: target.isFullscreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right"
            default: "xmark"
            }
            button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        }
    }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        let colors = [Tokens.Color.controlClose, Tokens.Color.controlMinimize, Tokens.Color.controlFullscreen]
        for (button, color) in zip(buttons, colors) { button.layer?.backgroundColor = color.cgColor }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
}
