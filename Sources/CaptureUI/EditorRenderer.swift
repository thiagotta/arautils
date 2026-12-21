import AppKit
import CaptureCore

/// Draws a capture and its marks, the same way on screen and into the result.
enum EditorRenderer {
    static func font(_ fontSize: CGFloat) -> NSFont { .systemFont(ofSize: fontSize, weight: .bold) }

    /// How large a text is drawn.
    static let measure: TextMeasure = { text, fontSize in
        let size = NSAttributedString(string: text.isEmpty ? " " : text, attributes: [.font: font(fontSize)]).size()
        return CGSize(width: ceil(size.width), height: ceil(size.height))
    }

    /// In a context whose origin is the capture's top left, in points, y down. `hiding` is a mark
    /// being edited in a text field, drawn there instead.
    static func draw(_ document: EditorDocument, image: CGImage, in context: CGContext, draft: MarkKind? = nil, hiding: Int? = nil) {
        context.saveGState()
        context.translateBy(x: 0, y: document.size.height)
        context.scaleBy(x: 1, y: -1)
        context.draw(image, in: CGRect(origin: .zero, size: document.size))
        context.restoreGState()
        for mark in document.marks where mark.id != hiding { draw(mark.kind, in: context) }
        if let draft { draw(draft, in: context) }
    }

    static func draw(_ kind: MarkKind, in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        switch kind {
        case .pen(let points, let color, let size):
            guard let first = points.first else { return }
            context.setStrokeColor(cg(color.rgba))
            context.setLineWidth(size.lineWidth)
            context.setLineCap(.round)
            context.setLineJoin(.round)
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
