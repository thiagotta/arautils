import AppKit
import CaptureCore
import Testing
@testable import CaptureUI

/// A white page, 100 × 60 points at 2 pixels a point, with a black bar where text would be.
private func page() -> CGImage {
    let context = CGContext(
        data: nil, width: 200, height: 120, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    context.setFillColor(gray: 1, alpha: 1)
    context.fill(CGRect(x: 0, y: 0, width: 200, height: 120))
    context.setFillColor(gray: 0, alpha: 1)
    // 20 to 80 points across, 20 to 30 points down.
    context.fill(CGRect(x: 40, y: 120 - 60, width: 120, height: 20))
    return context.makeImage()!
}

private func pixels(_ image: CGImage) -> [UInt8] {
    var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
    bytes.withUnsafeMutableBytes { buffer in
        let context = CGContext(
            data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }
    return bytes
}

@MainActor @Suite struct EditorRendererTests {
    @Test func aCoverTakesThePageColourAndLeavesNoTextPixel() throws {
        let image = page()
        let fill = try #require(EditorPixels(image, scale: 2)).fill(around: CGRect(x: 18, y: 18, width: 64, height: 14))
        #expect(fill == EditorRGBA(1, 1, 1), "the edge is page, not text")
        var document = EditorDocument(size: CGSize(width: 100, height: 60))
        document.marks = [Mark(id: 1, kind: .cover(CGRect(x: 18, y: 18, width: 64, height: 14), fill: fill))]
        let result = try #require(EditorRenderer.result(document, image: image, scale: 2))
        #expect(result.width == 200 && result.height == 120)
        #expect(!pixels(result).contains(0), "no black pixel is left")
    }

    @Test func theResultIsTheCropAtFullResolution() throws {
        var document = EditorDocument(size: CGSize(width: 100, height: 60))
        document.crop = CGRect(x: 20, y: 20, width: 30, height: 10)
        let result = try #require(EditorRenderer.result(document, image: page(), scale: 2))
        #expect(result.width == 60 && result.height == 20)
        #expect(pixels(result).allSatisfy { $0 == 0 || $0 == 255 } && pixels(result)[0] == 0, "only the black bar, at its top left")
    }

    @Test func marksAreDrawnWhereTheyAre() throws {
        var document = EditorDocument(size: CGSize(width: 100, height: 60))
        document.marks = [Mark(id: 1, kind: .box(CGRect(x: 60, y: 40, width: 30, height: 15), color: .red, size: .thick))]
        let bytes = pixels(try #require(EditorRenderer.result(document, image: page(), scale: 2)))
        func pixel(_ x: Int, _ y: Int) -> [UInt8] { let i = (y * 200 + x) * 4; return Array(bytes[i..<i + 3]) }
        #expect(pixel(120, 100) == [255, 59, 48], "on the box's left edge, 60 points across and 50 down")
        #expect(pixel(150, 100) == [255, 255, 255], "inside it the page")
    }

    @Test func roomPastTheCaptureIsClear() throws {
        var document = EditorDocument(size: CGSize(width: 100, height: 60))
        document.crop = CGRect(x: 0, y: 0, width: 100, height: 80)
        let result = try #require(EditorRenderer.result(document, image: page(), scale: 2))
        #expect(result.width == 200 && result.height == 160)
        let bytes = pixels(result)
        // Top left is the page; bottom left, in the room, is clear.
        #expect(bytes[3] == 255 && bytes[0] == 255)
        #expect(bytes[(159 * 200) * 4 + 3] == 0)
    }
}
