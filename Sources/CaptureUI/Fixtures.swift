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

    private static func adjusting(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> CaptureHighlight {
        .adjusting(CGRect(x: x, y: y, width: width, height: height), display: 1)
    }

    /// The left end of the first line of text in the front window, where pixels change.
    private static let lineEdge = CGPoint(x: 320.2, y: 178.3)

    public static let highlights: [(name: String, highlight: CaptureHighlight?, magnifier: CGPoint?)] = [
        ("choosing", nil, nil), ("dragging", area(180, 120, 420, 260), nil), ("tiny", area(400, 250, 6, 5), nil),
        ("corner-top-left", area(0, 0, 220, 140), nil), ("corner-top-right", area(700, 0, 200, 140), nil),
        ("corner-bottom-left", area(0, 430, 40, 130), nil), ("corner-bottom-right", area(700, 430, 200, 130), nil),
        ("everything", area(0, 0, 900, 560), nil),
        ("window", .window(windows[0].frame, display: 1), nil), ("window-covered", .window(windows[1].frame, display: 1), nil),
        ("magnifier", nil, lineEdge), ("magnifier-corner", nil, CGPoint(x: 895, y: 556)),
        ("magnifier-top-left", nil, CGPoint(x: 1, y: 1)),
        ("magnifier-dragging", area(180, 120, 420, 260), CGPoint(x: 599.7, y: 379.7)),
        ("magnifier-label", area(150, 100, 140, 70), CGPoint(x: 289.7, y: 169.7)),
        ("adjusting", adjusting(180, 120, 420, 260), nil), ("adjusting-small", adjusting(400, 250, 30, 20), nil),
        ("adjusting-edge", adjusting(0, 300, 300, 260), nil),
    ]

    /// The overlay as it looks on a screen that is light or dark.
    public static func overlay(
        _ highlight: CaptureHighlight?, magnifier: CGPoint? = nil, darkScreen: Bool, increasedContrast: Bool = false, scale: CGFloat = 2
    ) -> CGImage? {
        let display = DisplaySnapshot(id: display.id, frame: display.frame, scale: scale)
        let view = OverlayView(display: display, edgeWidth: increasedContrast ? 2 : 1, ringWidth: increasedContrast ? 3 : 2)
        guard let picture = screen(dark: darkScreen, scale: scale) else { return nil }
        view.show(picture)
        view.highlight(highlight)
        view.magnify(magnifier.map { MagnifierFocus(point: $0, display: display.id) })
        return draw(size: display.frame.size, scale: scale) { context in
            // Layers draw from the top, pictures of them from the bottom.
            context.translateBy(x: 0, y: display.frame.height)
            context.scaleBy(x: 1, y: -1)
            view.layer?.render(in: context)
        }
    }

    /// With `saved`, the buttons of a capture that has a file or not, shown as under the pointer.
    public static func notice(_ notice: CaptureNotice, preview: CGSize? = nil, buttons saved: Bool? = nil, copied: Bool = true) -> NSView {
        let picture = preview.flatMap { size in
            draw(size: size) { context in
                screen(dark: false).map { context.draw($0, in: CGRect(x: -90, y: size.height - 400, width: 900, height: 560)) }
            }
        }
        let thumbnail = saved.map {
            Thumbnail(actions: ThumbnailAction.available(copied: copied, saved: $0), png: Data(), fileName: "Screenshot.png", path: nil)
        }
        let view = NoticeView(notice, preview: picture.map { CapturedPicture(image: $0, scale: 2) }, thumbnail: thumbnail, style: .opaque)
        view.hover(saved != nil)
        return view
    }

    static func screen(dark: Bool, scale: CGFloat = 2) -> CGImage? {
        draw(size: display.frame.size, scale: scale) { context in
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

    private static func draw(size: CGSize, scale: CGFloat = 2, _ body: (CGContext) -> Void) -> CGImage? {
        guard let context = CGContext(
            data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.scaleBy(x: scale, y: scale)
        body(context)
        return context.makeImage()
    }
}
