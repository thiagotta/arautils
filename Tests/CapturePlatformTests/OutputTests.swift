import AppKit
import CaptureCore
import Foundation
import Testing
@testable import CapturePlatform

/// Red on the left half, blue on the right, so that a cut can be recognised.
private func picture(_ width: Int, _ height: Int, scale: CGFloat) -> CapturedPicture {
    let context = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
    context.fill(CGRect(x: 0, y: 0, width: width / 2, height: height))
    context.setFillColor(red: 0, green: 0, blue: 1, alpha: 1)
    context.fill(CGRect(x: width / 2, y: 0, width: width - width / 2, height: height))
    return CapturedPicture(image: context.makeImage()!, scale: scale)
}

private func temporaryFolder() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("arautils-tests-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

@Suite struct OutputTests {
    private let date = Date(timeIntervalSince1970: 1_797_284_497)

    @Test func thePictureHasItsPixelsAndItsSize() async throws {
        let capture = try #require(await PNGEncoder().encode(picture(400, 200, scale: 2), pixels: CGRect(x: 190, y: 10, width: 20, height: 30)))
        let bitmap = try #require(NSBitmapImageRep(data: capture.png))
        #expect(bitmap.pixelsWide == 20 && bitmap.pixelsHigh == 30)
        // The resolution in the file is a whole number of pixels per metre.
        #expect(abs(bitmap.size.width - 10) < 0.01 && abs(bitmap.size.height - 15) < 0.01, "\(bitmap.size)")
        let left = try #require(bitmap.colorAt(x: 9, y: 0)), right = try #require(bitmap.colorAt(x: 10, y: 0))
        #expect(left.redComponent > 0.99 && left.blueComponent < 0.01 && right.blueComponent > 0.99 && right.redComponent < 0.01)
    }

    @Test func thePreviewShrinksButNeverGrows() {
        func size(_ width: Int, _ height: Int) -> [Int] {
            let preview = PNGEncoder.preview(of: picture(width, height, scale: 2).image, scale: 2)
            return [preview.image.width, preview.image.height]
        }
        #expect(size(2940, 1912) == [369, 240] && size(40, 30) == [40, 30] && size(4000, 8) == [400, 1])
    }

    @Test func anImpossibleCutIsNoCapture() async {
        #expect(await PNGEncoder().encode(picture(10, 10, scale: 1), pixels: .zero) == nil)
    }

    @MainActor @Test func theClipboardGetsThePicture() {
        let pasteboard = NSPasteboard(name: .init("app.arautils.tests.\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        pasteboard.setString("before", forType: .string)
        #expect(Clipboard(pasteboard).write(png: Data([1, 2, 3])) == pasteboard.changeCount)
        #expect(pasteboard.data(forType: .png) == Data([1, 2, 3]) && pasteboard.string(forType: .string) == nil)
    }

    @MainActor @Test func theClipboardIsEmptiedOnlyIfNothingCameSince() throws {
        let pasteboard = NSPasteboard(name: .init("app.arautils.tests.\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        let clipboard = Clipboard(pasteboard)
        let first = try #require(clipboard.write(png: Data([1])))
        pasteboard.clearContents()
        pasteboard.setString("later", forType: .string)
        #expect(!clipboard.clear(ifUnchangedSince: first) && pasteboard.string(forType: .string) == "later")
        let second = try #require(clipboard.write(png: Data([2])))
        #expect(clipboard.clear(ifUnchangedSince: second) && pasteboard.data(forType: .png) == nil)
    }

    @Test func aSavedFileGoesToTheTrash() async throws {
        let parent = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: parent) }
        let store = CaptureStore(standard: parent)
        let path = try #require(await store.save(Data("one".utf8), at: date, in: nil))
        #expect(await store.trash(path) && !FileManager.default.fileExists(atPath: path))
        #expect(await !store.trash(path))
    }

    @Test func theDefaultFolderIsCreatedAndNothingIsReplaced() async throws {
        let parent = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: parent) }
        let folder = parent.appendingPathComponent("Screenshots")
        let store = CaptureStore(standard: folder)
        #expect(await store.save(Data("one".utf8), at: date, in: nil) == folder.appendingPathComponent(CaptureFileName.name(at: date)).path)
        #expect(await store.save(Data("two".utf8), at: date, in: nil) != nil)
        #expect(try Data(contentsOf: folder.appendingPathComponent(CaptureFileName.name(at: date))) == Data("one".utf8))
        #expect(try Data(contentsOf: folder.appendingPathComponent(CaptureFileName.name(at: date, attempt: 2))) == Data("two".utf8))
        #expect(store.name(of: nil) == "Screenshots")
    }

    @Test func aChosenFolderThatIsGoneIsNotCreated() async throws {
        let parent = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: parent) }
        let gone = parent.appendingPathComponent("Disk").path
        let store = CaptureStore(standard: parent.appendingPathComponent("unused"))
        #expect(await store.save(Data("one".utf8), at: date, in: gone) == nil)
        #expect(!FileManager.default.fileExists(atPath: gone) && store.name(of: gone) == "Disk")
        #expect(try FileManager.default.contentsOfDirectory(atPath: parent.path).isEmpty)
    }
}
