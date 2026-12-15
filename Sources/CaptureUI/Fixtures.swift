import AppKit
import AraDesign
import CaptureCore

/// Made-up screens and captures for the snapshot gallery.
@MainActor
public enum CaptureFixtures {
    public nonisolated static let display = DisplaySnapshot(id: 1, frame: CGRect(x: 0, y: 0, width: 900, height: 560), scale: 2)
    nonisolated static let windows = [
        ScreenWindow(id: 1, frame: CGRect(x: 300, y: 130, width: 420, height: 300)),
        ScreenWindow(id: 2, frame: CGRect(x: 110, y: 70, width: 380, height: 260)),
    ]

    private static func area(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> CaptureHighlight {
        .area(CGRect(x: x, y: y, width: width, height: height), display: 1)
    }

    public static let highlights: [(name: String, highlight: CaptureHighlight?)] = [
        ("choosing", nil), ("dragging", area(180, 120, 420, 260)), ("tiny", area(400, 250, 6, 5)),
        ("corner-top-left", area(0, 0, 220, 140)), ("corner-top-right", area(700, 0, 200, 140)),
        ("corner-bottom-left", area(0, 430, 40, 130)), ("corner-bottom-right", area(700, 430, 200, 130)),
        ("everything", area(0, 0, 900, 560)),
        ("window", .window(windows[0].frame, display: 1)), ("window-covered", .window(windows[1].frame, display: 1)),
    ]

    /// The overlay as it looks on a screen that is light or dark.
    public static func overlay(_ highlight: CaptureHighlight?, darkScreen: Bool, increasedContrast: Bool = false) -> CGImage? {
        let view = OverlayView(display: display, edgeWidth: increasedContrast ? 2 : 1, ringWidth: increasedContrast ? 3 : 2)
        guard let picture = screen(dark: darkScreen) else { return nil }
        view.show(picture)
        view.highlight(highlight)
        return draw(size: display.frame.size) { context in
            // Layers draw from the top, pictures of them from the bottom.
            context.translateBy(x: 0, y: display.frame.height)
            context.scaleBy(x: 1, y: -1)
            view.layer?.render(in: context)
        }
    }

    public static func notice(_ notice: CaptureNotice, preview: CGSize? = nil) -> NSView {
        let picture = preview.flatMap { size in
            draw(size: size) { context in
                screen(dark: false).map { context.draw($0, in: CGRect(x: -90, y: size.height - 400, width: 900, height: 560)) }
            }
        }
        return NoticeView(notice, preview: picture.map { CapturedPicture(image: $0, scale: 2) }, style: .opaque)
    }

    static func screen(dark: Bool) -> CGImage? {
        draw(size: display.frame.size) { context in
            func fill(_ white: CGFloat, _ rect: CGRect) {
                context.setFillColor(gray: white, alpha: 1)
                context.fill(CGRect(x: rect.minX, y: display.frame.height - rect.maxY, width: rect.width, height: rect.height))
            }
            fill(dark ? 0.08 : 0.97, display.frame)
            fill(dark ? 0.16 : 0.88, CGRect(x: 0, y: 0, width: 900, height: 24))
            for window in windows.reversed() {
                fill(dark ? 0.3 : 0.72, window.frame.insetBy(dx: -1, dy: -1))
                fill(dark ? 0.13 : 1, window.frame)
                fill(dark ? 0.2 : 0.92, CGRect(x: window.frame.minX, y: window.frame.minY, width: window.frame.width, height: 28))
                for line in 0..<Int((window.frame.height - 60) / 18) {
                    fill(dark ? 0.55 : 0.45, CGRect(x: window.frame.minX + 20, y: window.frame.minY + 46 + CGFloat(line) * 18, width: 160 + CGFloat(line * 53 % 140), height: 6))
                }
            }
        }
    }

    private static func draw(size: CGSize, _ body: (CGContext) -> Void) -> CGImage? {
        guard let context = CGContext(
            data: nil, width: Int(size.width * 2), height: Int(size.height * 2), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.scaleBy(x: 2, y: 2)
        body(context)
        return context.makeImage()
    }
}
