import AppKit
import AraDesign
import CaptureCore

/// Where the magnifier goes. Coordinates count from the top left of the display.
enum MagnifierPlacement {
    static let gap = Tokens.Space.xl

    /// Below and to the right of the pointer, or on the other side where there is no room; away
    /// from the size label if it can be.
    static func frame(at pointer: CGPoint, size: CGFloat, in bounds: CGRect, avoiding label: CGRect? = nil) -> CGRect {
        let right = pointer.x + gap, left = pointer.x - gap - size
        let below = pointer.y + gap, above = pointer.y - gap - size
        let candidates = [(right, below), (left, below), (right, above), (left, above)]
            .map { CGRect(x: $0.0, y: $0.1, width: size, height: size) }
        let fitting = candidates.filter { bounds.contains($0) }
        if let free = fitting.first(where: { candidate in label.map { !candidate.intersects($0) } ?? true }) { return free }
        if let any = fitting.first { return any }
        // A display smaller than the magnifier: as much of it as fits.
        let x = min(max(right, bounds.minX), bounds.maxX - size), y = min(max(below, bounds.minY), bounds.maxY - size)
        return CGRect(x: x, y: y, width: size, height: size)
    }

    /// The pixels shown, as columns and rows of the picture, and where they lie in the magnifier.
    /// Near the edge of the display fewer are shown, and the rest is black.
    static func visible(around pointer: CGPoint, on display: DisplaySnapshot) -> (pixels: CGRect, inMagnifier: CGRect) {
        let count = Tokens.Capture.magnifierPixels, zoom = Tokens.Capture.magnifierZoom
        let columns = Int((display.frame.width * display.scale).rounded()), rows = Int((display.frame.height * display.scale).rounded())
        let column = min(max(Int(((pointer.x - display.frame.minX) * display.scale).rounded(.down)), 0), columns - 1)
        let row = min(max(Int(((pointer.y - display.frame.minY) * display.scale).rounded(.down)), 0), rows - 1)
        let first = (column - count / 2, row - count / 2)
        let low = (max(first.0, 0), max(first.1, 0))
        let high = (min(first.0 + count, columns), min(first.1 + count, rows))
        let pixels = CGRect(x: low.0, y: low.1, width: high.0 - low.0, height: high.1 - low.1)
        let inside = CGRect(
            x: CGFloat(low.0 - first.0) * zoom, y: CGFloat(low.1 - first.1) * zoom,
            width: pixels.width * zoom, height: pixels.height * zoom
        )
        return (pixels, inside)
    }
}

/// The frozen pixels around the pointer, enlarged, with a grid and the one under the pointer framed.
/// Each move draws the 15 × 15 pixels into a small bitmap without interpolation: a layer's own
/// filter is not honoured everywhere, and a blurred pixel is no use for aiming.
@MainActor
final class MagnifierLayer: CALayer {
    private let zoomed = CALayer()
    private let scale: CGFloat
    private let grid = CAShapeLayer()
    private let middle = CAShapeLayer()
    private let middleOutline = CAShapeLayer()
    private let ring = CAShapeLayer()
    private let ringOutline = CAShapeLayer()
    private let inner = CALayer()

    init(scale: CGFloat, edgeWidth: CGFloat) {
        self.scale = scale
        super.init()
        let size = Tokens.Capture.magnifierSize, zoom = Tokens.Capture.magnifierZoom
        let bounds = CGRect(x: 0, y: 0, width: size, height: size)
        frame = bounds
        contentsScale = scale
        inner.frame = bounds
        inner.cornerRadius = Tokens.Radius.tile
        inner.masksToBounds = true
        inner.backgroundColor = NSColor.black.cgColor
        addSublayer(inner)
        zoomed.magnificationFilter = .nearest
        zoomed.contentsGravity = .resize
        inner.addSublayer(zoomed)
        let lines = CGMutablePath()
        for index in 1..<Tokens.Capture.magnifierPixels {
            let at = CGFloat(index) * zoom
            lines.move(to: CGPoint(x: at, y: 0))
            lines.addLine(to: CGPoint(x: at, y: size))
            lines.move(to: CGPoint(x: 0, y: at))
            lines.addLine(to: CGPoint(x: size, y: at))
        }
        grid.path = lines
        grid.strokeColor = Tokens.Color.captureGrid.cgColor
        grid.lineWidth = 1 / scale
        grid.frame = bounds
        inner.addSublayer(grid)
        let hairline = 1 / scale
        let centre = CGRect(x: size / 2 - zoom / 2, y: size / 2 - zoom / 2, width: zoom, height: zoom)
        for (layer, rect, width, colour) in [
            (middleOutline, centre.insetBy(dx: -edgeWidth - hairline / 2, dy: -edgeWidth - hairline / 2), hairline, Tokens.Color.captureEdgeOutline),
            (middle, centre.insetBy(dx: -edgeWidth / 2, dy: -edgeWidth / 2), edgeWidth, Tokens.Color.captureEdge),
        ] {
            layer.path = CGPath(rect: rect, transform: nil)
            layer.fillColor = nil
            layer.strokeColor = colour.cgColor
            layer.lineWidth = width
            layer.frame = bounds
            inner.addSublayer(layer)
        }
        let radius = Tokens.Radius.tile
        for (layer, inset, width, colour) in [
            (ringOutline, -edgeWidth - hairline / 2, hairline, Tokens.Color.captureEdgeOutline),
            (ring, -edgeWidth / 2, edgeWidth, Tokens.Color.captureEdge),
        ] {
            layer.path = CGPath(roundedRect: bounds.insetBy(dx: inset, dy: inset), cornerWidth: radius - inset, cornerHeight: radius - inset, transform: nil)
            layer.fillColor = nil
            layer.strokeColor = colour.cgColor
            layer.lineWidth = width
            layer.frame = bounds
            addSublayer(layer)
        }
        [zoomed, grid, middle, middleOutline, ring, ringOutline].forEach { $0.contentsScale = scale }
    }

    override init(layer: Any) {
        scale = (layer as? MagnifierLayer)?.scale ?? 2
        super.init(layer: layer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Shows the pixels of `image` around `pointer`, a point of `display`.
    func show(_ image: CGImage, around pointer: CGPoint, on display: DisplaySnapshot) {
        let (pixels, inMagnifier) = MagnifierPlacement.visible(around: pointer, on: display)
        zoomed.frame = inMagnifier
        zoomed.contents = Self.enlarge(image, pixels: pixels, to: inMagnifier.size, scale: scale)
    }

    func clear() { zoomed.contents = nil }

    /// Each pixel as a square of whole pixels of the display.
    private static func enlarge(_ image: CGImage, pixels: CGRect, to size: CGSize, scale: CGFloat) -> CGImage? {
        guard let cut = image.cropping(to: pixels), let context = CGContext(
            data: nil, width: Int((size.width * scale).rounded()), height: Int((size.height * scale).rounded()), bitsPerComponent: 8,
            bytesPerRow: 0, space: image.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else { return nil }
        context.interpolationQuality = .none
        context.draw(cut, in: CGRect(x: 0, y: 0, width: context.width, height: context.height))
        return context.makeImage()
    }
}
