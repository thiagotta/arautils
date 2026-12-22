import AppKit
import AraDesign
import CaptureCore

/// Draws a capture and its marks, the same way on screen and into the result.
enum EditorRenderer {
    static func font(_ fontSize: CGFloat) -> NSFont { .systemFont(ofSize: fontSize, weight: .bold) }

    /// How large a text is drawn.
    static let measure: TextMeasure = { text, fontSize in
        let size = NSAttributedString(string: text.isEmpty ? " " : text, attributes: [.font: font(fontSize)]).size()
        return CGSize(width: ceil(size.width), height: ceil(size.height))
    }

    static let spotlightDim = CGColor(gray: 0, alpha: Tokens.Marks.spotlightDim)
    static let block = Tokens.Marks.pixelBlock
    static let highlighterAlpha = Tokens.Marks.highlighterAlpha

    /// In a context whose origin is the capture's top left, in points, y down. `hiding` is a mark
    /// being edited in a text field, drawn there instead.
    ///
    /// Covers and pixelated areas come first, then the spotlights' dimming, then the other marks in
    /// order: marks are never dimmed, and what is hidden is dimmed like the rest.
    static func draw(_ document: EditorDocument, image: CGImage, in context: CGContext, draft: MarkKind? = nil, hiding: Int? = nil) {
        context.saveGState()
        context.translateBy(x: 0, y: document.size.height)
        context.scaleBy(x: 1, y: -1)
        context.draw(image, in: CGRect(origin: .zero, size: document.size))
        context.restoreGState()
        let kinds = document.marks.filter { $0.id != hiding }.map(\.kind) + (draft.map { [$0] } ?? [])
        let scale = CGFloat(image.width) / max(1, document.size.width)
        for kind in kinds where kind.staysOnCapture {
            if case .pixelate(let rect) = kind { pixelate(rect, image: image, scale: scale, in: context) } else if case .cover = kind { draw(kind, in: context) }
        }
        let spotlights = kinds.compactMap { if case .spotlight(let rect) = $0 { rect } else { nil } }
        if !spotlights.isEmpty {
            // In a layer of its own, so that clearing the spotlights clears only the dimming.
            context.saveGState()
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            context.setFillColor(spotlightDim)
            context.fill(CGRect(origin: .zero, size: document.size))
            context.setBlendMode(.clear)
            for rect in spotlights { context.fill(rect) }
            context.endTransparencyLayer()
            context.restoreGState()
        }
        for kind in kinds where !kind.staysOnCapture { draw(kind, in: context) }
    }

    /// One kind of mark. Pixelated areas and spotlights need the document: see `draw(_:image:in:)`.
    static func draw(_ kind: MarkKind, in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        switch kind {
        case .pen(let points, let color, let size):
            guard !points.isEmpty else { return }
            context.setStrokeColor(cg(color.rgba))
            context.setLineWidth(size.lineWidth)
            context.setLineCap(.round)
            context.setLineJoin(.round)
            stroke(points, in: context)
        case .highlighter(let points, let color, let size):
            guard !points.isEmpty else { return }
            // Multiplied: text under the band stays as dark as it was. One path, so overlaps do not darken.
            context.setBlendMode(.multiply)
            var rgba = color.rgba
            rgba.alpha = highlighterAlpha
            context.setStrokeColor(cg(rgba))
            context.setLineWidth(size.highlighterWidth)
            context.setLineCap(.round)
            context.setLineJoin(.round)
            stroke(points, in: context)
        case .oval(let rect, let color, let size):
            context.setStrokeColor(cg(color.rgba))
            context.setLineWidth(size.lineWidth)
            context.strokeEllipse(in: rect)
        case .step(let number, let at, let color, let size):
            let radius = size.stepDiameter / 2
            let disc = CGRect(x: at.x - radius, y: at.y - radius, width: radius * 2, height: radius * 2)
            context.setFillColor(cg(color.rgba))
            context.fillEllipse(in: disc)
            if color == .white {
                // Seen on a white page too.
                context.setStrokeColor(CGColor(gray: 0, alpha: 0.35))
                context.setLineWidth(1)
                context.strokeEllipse(in: disc.insetBy(dx: 0.5, dy: 0.5))
            }
            let ink: NSColor = color == .yellow || color == .white ? .black : .white
            let label = "\(number)" as NSString
            let attributes: [NSAttributedString.Key: Any] = [.font: font(size.stepDiameter * 0.55), .foregroundColor: ink]
            let measured = label.size(withAttributes: attributes)
            let graphics = NSGraphicsContext(cgContext: context, flipped: true)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = graphics
            label.draw(at: CGPoint(x: at.x - measured.width / 2, y: at.y - measured.height / 2), withAttributes: attributes)
            NSGraphicsContext.restoreGraphicsState()
        case .spotlight, .pixelate:
            // Drawn with the document.
            break
        case .arrow(let from, let to, let color, let size):
            let length = hypot(to.x - from.x, to.y - from.y)
            guard length > 0 else { return }
            let head = min(Editor.headLength(size), length)
            let ux = (to.x - from.x) / length, uy = (to.y - from.y) / length
            let base = CGPoint(x: to.x - ux * head, y: to.y - uy * head)
            let half = head * 0.45
            context.setStrokeColor(cg(color.rgba))
            context.setFillColor(cg(color.rgba))
            context.setLineWidth(size.lineWidth)
            context.setLineCap(.round)
            context.move(to: from)
            // Into the head, so that no gap shows under it.
            context.addLine(to: CGPoint(x: base.x + ux * head * 0.3, y: base.y + uy * head * 0.3))
            context.strokePath()
            context.move(to: to)
            context.addLine(to: CGPoint(x: base.x - uy * half, y: base.y + ux * half))
            context.addLine(to: CGPoint(x: base.x + uy * half, y: base.y - ux * half))
            context.closePath()
            context.fillPath()
        case .box(let rect, let color, let size):
            context.setStrokeColor(cg(color.rgba))
            context.setLineWidth(size.lineWidth)
            context.setLineJoin(.round)
            context.stroke(rect)
        case .text(let text, let at, let color, let size):
            let graphics = NSGraphicsContext(cgContext: context, flipped: true)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = graphics
            (text as NSString).draw(at: at, withAttributes: [.font: font(size.fontSize), .foregroundColor: ns(color.rgba)])
            NSGraphicsContext.restoreGraphicsState()
        case .cover(let rect, let fill):
            context.setFillColor(cg(fill))
            context.fill(rect)
        }
    }

    /// A smooth line through the points.
    private static func stroke(_ points: [CGPoint], in context: CGContext) {
        let first = points[0]
        context.move(to: first)
        if points.count == 1 {
            context.addLine(to: first)
        } else {
            // Through the middles of the segments, with the points as controls: smooth, and still
            // through where the pointer went at the ends.
            for (a, b) in zip(points, points.dropFirst()).dropLast() {
                context.addQuadCurve(to: CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), control: a)
            }
            let last = points[points.count - 1]
            context.addQuadCurve(to: last, control: points[points.count - 2])
        }
        context.strokePath()
    }

    /// The area as blocks of their average colour, from the capture's own pixels.
    static func pixelate(_ rect: CGRect, image: CGImage, scale: CGFloat, in context: CGContext) {
        let pixels = CGRect(x: rect.minX * scale, y: rect.minY * scale, width: rect.width * scale, height: rect.height * scale)
            .integral.intersection(CGRect(x: 0, y: 0, width: image.width, height: image.height))
        guard !pixels.isNull, pixels.width >= 1, pixels.height >= 1, let blocks = Pixelated.shared.image(image, pixels, side: block * scale) else { return }
        let target = CGRect(x: pixels.minX / scale, y: pixels.minY / scale, width: pixels.width / scale, height: pixels.height / scale)
        context.saveGState()
        context.interpolationQuality = .none
        context.translateBy(x: target.minX, y: target.maxY)
        context.scaleBy(x: 1, y: -1)
        context.draw(blocks, in: CGRect(origin: .zero, size: target.size))
        context.restoreGState()
    }

    /// The crop with its marks at the capture's own pixels. Covered pixels are painted over.
    static func result(_ document: EditorDocument, image: CGImage, scale: CGFloat) -> CGImage? {
        let pixels = CGRect(
            x: document.crop.minX * scale, y: document.crop.minY * scale, width: document.crop.width * scale, height: document.crop.height * scale
        ).integral
        guard pixels.width >= 1, pixels.height >= 1, let context = CGContext(
            data: nil, width: Int(pixels.width), height: Int(pixels.height), bitsPerComponent: 8, bytesPerRow: 0,
            space: image.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.interpolationQuality = .none
        // Top left, y down, in points of the whole capture.
        context.translateBy(x: 0, y: pixels.height)
        context.scaleBy(x: 1, y: -1)
        context.translateBy(x: -pixels.minX, y: -pixels.minY)
        context.scaleBy(x: scale, y: scale)
        draw(document, image: image, in: context)
        return context.makeImage()
    }

    static func cg(_ rgba: EditorRGBA) -> CGColor {
        CGColor(srgbRed: rgba.red, green: rgba.green, blue: rgba.blue, alpha: rgba.alpha)
    }

    static func ns(_ rgba: EditorRGBA) -> NSColor {
        NSColor(srgbRed: rgba.red, green: rgba.green, blue: rgba.blue, alpha: rgba.alpha)
    }
}

/// The capture's pixels as bytes, for the colour of a cover.
final class EditorPixels: @unchecked Sendable {
    private let bytes: [UInt8]
    private let width: Int, height: Int
    private let scale: CGFloat

    init?(_ image: CGImage, scale: CGFloat) {
        let width = image.width, height = image.height
        self.width = width
        self.height = height
        self.scale = scale
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        self.bytes = bytes
    }

    /// The most common colour just outside the rectangle, in points from the top left.
    func fill(around rect: CGRect) -> EditorRGBA {
        let box = CGRect(x: rect.minX * scale, y: rect.minY * scale, width: rect.width * scale, height: rect.height * scale).integral.insetBy(dx: -1, dy: -1)
        let left = max(0, Int(box.minX)), right = min(width - 1, Int(box.maxX) - 1)
        let top = max(0, Int(box.minY)), bottom = min(height - 1, Int(box.maxY) - 1)
        guard left <= right, top <= bottom else { return EditorRGBA(0.5, 0.5, 0.5) }
        var pixels: [(UInt8, UInt8, UInt8)] = []
        func add(_ x: Int, _ y: Int) {
            // Rows are stored from the top.
            let i = (y * width + x) * 4
            pixels.append((bytes[i], bytes[i + 1], bytes[i + 2]))
        }
        let stepX = max(1, (right - left) / 500), stepY = max(1, (bottom - top) / 500)
        for x in stride(from: left, through: right, by: stepX) {
            add(x, top)
            add(x, bottom)
        }
        for y in stride(from: top, through: bottom, by: stepY) {
            add(left, y)
            add(right, y)
        }
        return CoverColor.mostCommon(pixels)
    }
}

/// Pixelated areas, kept by picture and rectangle: the canvas redraws them often.
final class Pixelated: @unchecked Sendable {
    static let shared = Pixelated()
    private struct Key: Hashable {
        let image: ObjectIdentifier
        let x, y, width, height: Int
    }
    private var kept: [Key: CGImage] = [:]
    private let lock = NSLock()

    /// One pixel per block of `side` pixels, each the average of its block.
    func image(_ image: CGImage, _ pixels: CGRect, side: CGFloat) -> CGImage? {
        let key = Key(image: ObjectIdentifier(image), x: Int(pixels.minX), y: Int(pixels.minY), width: Int(pixels.width), height: Int(pixels.height))
        lock.lock()
        defer { lock.unlock() }
        if let found = kept[key] { return found }
        // Image space has its origin at the top left.
        guard let part = image.cropping(to: pixels) else { return nil }
        let columns = max(1, Int((pixels.width / side).rounded(.up))), rows = max(1, Int((pixels.height / side).rounded(.up)))
        guard let context = CGContext(
            data: nil, width: columns, height: rows, bitsPerComponent: 8, bytesPerRow: 0,
            space: image.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        // High quality averages what it shrinks.
        context.interpolationQuality = .high
        context.draw(part, in: CGRect(x: 0, y: 0, width: columns, height: rows))
        guard let small = context.makeImage() else { return nil }
        if kept.count > 64 { kept.removeAll() }
        kept[key] = small
        return small
    }
}
