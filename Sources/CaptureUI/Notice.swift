import AppKit
import AraDesign
import CaptureCore

/// What the corner shows: the capture and one line, or what went wrong.
final class NoticeView: NSView {
    static let problemWidth: CGFloat = 280
    static let widestLine: CGFloat = 280

    init(_ notice: CaptureNotice, preview: CapturedPicture?, style: HUDBackgroundView.Style? = nil) {
        super.init(frame: .zero)
        let background = HUDBackgroundView(style: style, cornerRadius: Tokens.Radius.tile)
        let padding = Tokens.Space.sm
        let line = NSTextField(wrappingLabelWithString: notice.text)
        line.font = Tokens.Typeface.tileTitle
        line.textColor = .labelColor
        line.isSelectable = false
        var size: CGSize
        if notice.isProblem {
            let symbol = NSImageView()
            symbol.image = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: "Problem")?
                .withSymbolConfiguration(.init(pointSize: 14, weight: .regular))
            symbol.contentTintColor = .systemRed
            let side: CGFloat = 20
            let width = Self.problemWidth - 2 * padding - side - padding
            let height = ceil(line.sizeThatFits(NSSize(width: width, height: .greatestFiniteMagnitude)).height)
            size = CGSize(width: Self.problemWidth, height: max(height, side) + 2 * padding)
            symbol.frame = NSRect(x: padding, y: (size.height - side) / 2, width: side, height: side)
            line.frame = NSRect(x: 2 * padding + side, y: (size.height - height) / 2, width: width, height: height)
            background.contentView.addSubview(symbol)
        } else {
            line.maximumNumberOfLines = 1
            line.lineBreakMode = .byTruncatingMiddle
            line.alignment = .center
            let natural = line.sizeThatFits(NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude))
            let text = CGSize(width: min(ceil(natural.width), Self.widestLine), height: ceil(natural.height))
            let picture = preview.map {
                CGSize(width: CGFloat($0.image.width) / $0.scale, height: CGFloat($0.image.height) / $0.scale)
            }
            let width = max(text.width, picture?.width ?? 0)
            size = CGSize(width: width + 2 * padding, height: text.height + 2 * padding)
            line.frame = NSRect(x: padding, y: padding, width: width, height: text.height)
            if let preview, let picture {
                let view = PreviewView(preview.image)
                view.frame = NSRect(
                    x: (padding + (width - picture.width) / 2).rounded(), y: line.frame.maxY + Tokens.Space.xs,
                    width: picture.width, height: picture.height
                )
                background.contentView.addSubview(view)
                size.height = view.frame.maxY + padding
            }
        }
        background.contentView.addSubview(line)
        frame = NSRect(origin: .zero, size: size)
        background.frame = bounds
        addSubview(background)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}

private final class PreviewView: NSView {
    private let image: CGImage
    init(_ image: CGImage) {
        self.image = image
        super.init(frame: .zero)
        wantsLayer = true
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func draw(_ dirtyRect: NSRect) {
        // Tiny pictures have no room for round corners.
        let radius = min(Tokens.Radius.thumb, bounds.width / 4, bounds.height / 4)
        let path = NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius)
        NSGraphicsContext.saveGraphicsState()
        path.addClip()
        NSGraphicsContext.current?.cgContext.draw(image, in: bounds)
        // Half of the line lies outside and is cut off.
        path.lineWidth = 2 / max(1, window?.backingScaleFactor ?? 2)
        Tokens.Color.thumbnailOutline.setStroke()
        path.stroke()
        NSGraphicsContext.restoreGraphicsState()
    }
}

/// Shows the confirmation or a problem in the lower right corner for a while.
@MainActor
public final class CaptureNoticeController: CaptureNoticePresenting {
    private var panel: NSPanel?
    private var timer: Timer?

    public init() {}

    public func show(_ notice: CaptureNotice, preview: CapturedPicture?, on display: DisplaySnapshot?) {
        _ = dismiss()
        let view = NoticeView(notice, preview: preview)
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        let screen = NSScreen.screens.first { ($0.deviceDescription[key] as? NSNumber)?.uint32Value == display?.id } ?? NSScreen.main ?? NSScreen.screens.first
        let visible = screen?.visibleFrame ?? .zero
        let panel = NSPanel(
            contentRect: NSRect(
                x: visible.maxX - view.frame.width - Tokens.Space.lg, y: visible.minY + Tokens.Space.lg,
                width: view.frame.width, height: view.frame.height
            ), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.canHide = false
        panel.animationBehavior = .none
        panel.isReleasedWhenClosed = false
        panel.ignoresMouseEvents = true
        panel.contentView = view
        panel.orderFrontRegardless()
        self.panel = panel
        announce(notice.text, from: NSApp as Any)
        timer = Timer.scheduledTimer(withTimeInterval: notice.isProblem ? Tokens.Motion.problem : Tokens.Motion.confirmation, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { _ = self?.dismiss() }
        }
    }

    public func dismiss() -> Bool {
        timer?.invalidate()
        timer = nil
        guard let panel else { return false }
        panel.orderOut(nil)
        self.panel = nil
        return true
    }

    /// For live checks.
    public var frame: CGRect? { panel?.frame }
}
