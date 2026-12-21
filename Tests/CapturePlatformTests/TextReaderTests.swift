import AppKit
import CaptureCore
import CoreImage.CIFilterBuiltins
import Testing
@testable import CapturePlatform

/// Black text on white, at 2 pixels per point, lines from the top.
private func page(_ lines: [String], width: CGFloat = 400, size: CGFloat = 20) -> CGImage {
    let height = CGFloat(lines.count) * size * 2 + 40
    let image = NSImage(size: NSSize(width: width, height: height), flipped: true) { rect in
        NSColor.white.setFill()
        rect.fill()
        for (index, line) in lines.enumerated() {
            (line as NSString).draw(
                at: NSPoint(x: 20, y: 20 + CGFloat(index) * size * 2),
                withAttributes: [.font: NSFont.systemFont(ofSize: size), .foregroundColor: NSColor.black]
            )
        }
        return true
    }
    var rect = NSRect(origin: .zero, size: NSSize(width: width * 2, height: height * 2))
    return image.cgImage(forProposedRect: &rect, context: nil, hints: [.ctm: NSAffineTransform(transform: .init(scale: 2))])!
}

private func qrCode(_ text: String) -> CGImage {
    let filter = CIFilter.qrCodeGenerator()
    filter.message = Data(text.utf8)
    let output = filter.outputImage!.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
    // A white margin, as on a page.
    let page = output.composited(over: CIImage(color: .white).cropped(to: output.extent.insetBy(dx: -40, dy: -40)))
    return CIContext().createCGImage(page, from: page.extent)!
}

@Suite struct TextReaderTests {
    @Test func linesAreReadInOrder() async throws {
        let read = try #require(await VisionReader().read(CapturedPicture(image: page(["Hello there", "Second line", "Third"]), scale: 2), pixels: nil))
        #expect(read.lines == ["Hello there", "Second line", "Third"] && read.codes.isEmpty)
    }

    @Test func onlyThePixelsChosenAreRead() async throws {
        let image = page(["Keep this", "Not this"])
        // The upper half holds only the first line.
        let read = try #require(await VisionReader().read(CapturedPicture(image: image, scale: 2), pixels: CGRect(x: 0, y: 0, width: image.width, height: image.height / 2)))
        #expect(read.lines == ["Keep this"])
    }

    @Test func aQRCodeIsRead() async throws {
        let read = try #require(await VisionReader().read(CapturedPicture(image: qrCode("https://example.com/a"), scale: 2), pixels: nil))
        #expect(read.codes == ["https://example.com/a"])
    }

    @Test func sideBySideIsLeftToRight() {
        let lines = [
            Line(text: "right", box: CGRect(x: 0.6, y: 0.5, width: 0.2, height: 0.1)),
            Line(text: "below", box: CGRect(x: 0.1, y: 0.2, width: 0.2, height: 0.1)),
            Line(text: "left", box: CGRect(x: 0.1, y: 0.52, width: 0.2, height: 0.1)),
        ]
        #expect(Line.inReadingOrder(lines) == ["left", "right", "below"])
    }
}
