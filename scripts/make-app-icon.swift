// Makes Resources/AppIcon.icns from Resources/AppIcon.pdf, which is exported from IconArt.af.
// Usage: swift scripts/make-app-icon.swift
import AppKit

let resources = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Resources")
guard let artwork = NSImage(contentsOf: resources.appendingPathComponent("AppIcon.pdf")) else {
    print("error: cannot read Resources/AppIcon.pdf")
    exit(1)
}

func png(pixels: Int) -> Data? {
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )?.retagging(with: .sRGB), let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return nil }
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = context
    context.imageInterpolation = .high

    // macOS icon grid: an 824 pt body centred on a 1024 pt canvas. Shadows ignore the scale.
    let scale = CGFloat(pixels) / 1024
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
    shadow.shadowBlurRadius = 28 * scale
    shadow.shadowOffset = NSSize(width: 0, height: -12 * scale)
    shadow.set()
    // One layer, so that the shadow is that of the whole tile and not of each shape in it.
    context.cgContext.beginTransparencyLayer(auxiliaryInfo: nil)
    artwork.draw(in: NSRect(x: 100 * scale, y: 100 * scale, width: 824 * scale, height: 824 * scale))
    context.cgContext.endTransparencyLayer()
    return bitmap.representation(using: .png, properties: [:])
}

let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: iconset) }

// Nothing under 64 px: with its own 16 and 32 px pictures, macOS 26 shows the icon on a grey plate
// at those sizes. Without them it scales the larger ones down and leaves the plate out.
for (points, scale) in [(32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)] {
    let name = scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
    guard let data = png(pixels: points * scale) else { fatalError("cannot draw \(name)") }
    try data.write(to: iconset.appendingPathComponent(name))
}

let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset.path, "-o", resources.appendingPathComponent("AppIcon.icns").path]
try task.run()
task.waitUntilExit()
print(task.terminationStatus == 0 ? "Wrote Resources/AppIcon.icns" : "error: iconutil failed")
