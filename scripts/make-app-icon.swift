// Draws the AraUtils app icon and writes Resources/AppIcon.icns.
// Usage: swift scripts/make-app-icon.swift
import AppKit

let canvas: CGFloat = 1024

func drawIcon() -> NSImage {
    NSImage(size: NSSize(width: canvas, height: canvas), flipped: false) { _ in
        // macOS icon grid: an 824 pt rounded square centred on a 1024 pt canvas.
        let body = NSRect(x: 100, y: 100, width: 824, height: 824)
        let shape = NSBezierPath(roundedRect: body, xRadius: 186, yRadius: 186)

        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
        shadow.shadowBlurRadius = 28
        shadow.shadowOffset = NSSize(width: 0, height: -12)
        shadow.set()
        NSColor.black.setFill()
        shape.fill()
        NSGraphicsContext.restoreGraphicsState()

        NSGradient(colors: [
            NSColor(calibratedRed: 0.36, green: 0.42, blue: 0.98, alpha: 1),
            NSColor(calibratedRed: 0.16, green: 0.62, blue: 0.98, alpha: 1),
        ])?.draw(in: shape, angle: 60)

        // Two overlapping windows: the one behind is where you were, the one in front is where
        // you are going.
        func window(_ rect: NSRect, alpha: CGFloat) {
            let path = NSBezierPath(roundedRect: rect, xRadius: 56, yRadius: 56)
            NSColor.white.withAlphaComponent(alpha).setFill()
            path.fill()
        }
        window(NSRect(x: 250, y: 430, width: 400, height: 300), alpha: 0.45)
        NSGraphicsContext.saveGraphicsState()
        let lift = NSShadow()
        lift.shadowColor = NSColor(calibratedRed: 0.05, green: 0.15, blue: 0.5, alpha: 0.35)
        lift.shadowBlurRadius = 36
        lift.shadowOffset = NSSize(width: 0, height: -14)
        lift.set()
        window(NSRect(x: 374, y: 294, width: 400, height: 300), alpha: 1)
        NSGraphicsContext.restoreGraphicsState()
        return true
    }
}

func png(_ image: NSImage, pixels: Int) -> Data? {
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ) else { return nil }
    bitmap.size = NSSize(width: pixels, height: pixels)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    image.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])
}

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let iconset = root.appendingPathComponent(".build/AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

let icon = drawIcon()
for (points, scale) in [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)] {
    let name = scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
    try png(icon, pixels: points * scale)?.write(to: iconset.appendingPathComponent(name))
}

let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset.path, "-o", root.appendingPathComponent("Resources/AppIcon.icns").path]
try task.run()
task.waitUntilExit()
print(task.terminationStatus == 0 ? "Wrote Resources/AppIcon.icns" : "iconutil failed")
