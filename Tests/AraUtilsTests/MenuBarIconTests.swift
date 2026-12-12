import AppKit
import Testing
@testable import AraUtils

@MainActor struct MenuBarIconTests {
    private static let resources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Resources")

    /// How opaque the icon is at each point, 4 pixels to the point, from the top left.
    private func coverage(running: Bool) throws -> (CGFloat, CGFloat) -> CGFloat {
        let image = try #require(MenuBarIcon.image(switcherRunning: running, in: Self.resources))
        let bitmap = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 72, pixelsHigh: 72, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ))
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        image.draw(in: NSRect(x: 0, y: 0, width: 72, height: 72))
        return { x, y in bitmap.colorAt(x: Int(x * 4), y: Int(y * 4))?.alphaComponent ?? -1 }
    }

    @Test func bothStatesAreTemplatesOfOneSizeWithTheirDescription() throws {
        for (running, description) in [(true, "AraUtils"), (false, "AraUtils: window switching is off")] {
            let image = try #require(MenuBarIcon.image(switcherRunning: running, in: Self.resources))
            #expect(image.isTemplate)
            #expect(image.size == NSSize(width: 18, height: 18))
            #expect(image.accessibilityDescription == description)
        }
    }

    @Test func gearIsCutOutAroundAFilledEye() throws {
        let alpha = try coverage(running: true)
        #expect(alpha(8.4, 7) > 0.9, "eye")
        #expect(alpha(8.4, 5.2) < 0.1, "gear")
        #expect(alpha(2, 10) > 0.9, "head")
        #expect(alpha(16, 8) > 0.9, "beak")
        #expect(alpha(0.2, 0.2) < 0.1, "outside")
    }

    @Test func crossingOutAddsASlashAndLeavesTheHeadWhereItIs() throws {
        let on = try coverage(running: true), off = try coverage(running: false)
        #expect(on(16, 16) < 0.1)
        #expect(off(16, 16) > 0.9, "slash")
        for point in [(2.0, 12.0), (7.0, 16.0), (16.5, 8.0), (8.0, 1.5)] {
            #expect(on(point.0, point.1) > 0.9)
            #expect(off(point.0, point.1) > 0.9)
        }
    }

    @Test func aMissingPictureStillLeavesAnIcon() {
        let nowhere = URL(fileURLWithPath: "/nonexistent")
        #expect(MenuBarIcon.image(switcherRunning: true, in: nowhere) != nil)
        #expect(MenuBarIcon.image(switcherRunning: false, in: nowhere) != nil)
    }
}
