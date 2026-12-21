import AppKit
import AraCore
import CaptureCore
import ImageIO
import UniformTypeIdentifiers

/// Cuts, shrinks and encodes captures away from the main thread.
public struct PNGEncoder: CaptureEncoding {
    /// What the confirmation shows at most, in points.
    public static let previewSize = CGSize(width: 200, height: 120)

    public init() {}

    @concurrent
    public func encode(_ picture: CapturedPicture, pixels: CGRect?) async -> EncodedCapture? {
        guard let image = pixels.map({ picture.image.cropping(to: $0) }) ?? picture.image,
              let png = Self.png(of: image, scale: picture.scale) else { return nil }
        return EncodedCapture(
            png: png, preview: Self.preview(of: image, scale: picture.scale), picture: CapturedPicture(image: image, scale: picture.scale)
        )
    }

    @concurrent
    public func preview(_ picture: CapturedPicture, pixels: CGRect?) async -> CapturedPicture? {
        guard let image = pixels.map({ picture.image.cropping(to: $0) }) ?? picture.image else { return nil }
        return Self.preview(of: image, scale: picture.scale)
    }

    /// States the resolution, so that a picture from a Retina display is not pasted at twice its size.
    static func png(of image: CGImage, scale: CGFloat) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        let resolution = 72 * scale
        CGImageDestinationAddImage(destination, image, [
            kCGImagePropertyDPIWidth: resolution, kCGImagePropertyDPIHeight: resolution,
        ] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }

    static func preview(of image: CGImage, scale: CGFloat) -> CapturedPicture {
        let size = CGSize(width: CGFloat(image.width) / scale, height: CGFloat(image.height) / scale)
        let shrink = min(1, previewSize.width / size.width, previewSize.height / size.height)
        let width = max(1, Int((CGFloat(image.width) * shrink).rounded())), height = max(1, Int((CGFloat(image.height) * shrink).rounded()))
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: image.colorSpace.flatMap { $0.model == .rgb ? $0 : nil } ?? CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return CapturedPicture(image: image, scale: scale / shrink) }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return CapturedPicture(image: context.makeImage() ?? image, scale: scale)
    }
}

@MainActor
public final class Clipboard: ClipboardWriting {
    private let pasteboard: NSPasteboard

    public init(_ pasteboard: NSPasteboard = .general) { self.pasteboard = pasteboard }

    public func write(png: Data) -> Int? {
        pasteboard.clearContents()
        return pasteboard.setData(png, forType: .png) ? pasteboard.changeCount : nil
    }

    public func write(text: String) -> Int? {
        pasteboard.clearContents()
        return pasteboard.setString(text, forType: .string) ? pasteboard.changeCount : nil
    }

    public func clear(ifUnchangedSince change: Int) -> Bool {
        guard pasteboard.changeCount == change else { return false }
        pasteboard.clearContents()
        return true
    }
}

/// Writes captures into a folder, one at a time.
public actor CaptureStore: CaptureStoring {
    private let standard: URL

    public init(standard: URL = CaptureStore.standardFolder) { self.standard = standard }

    /// Screenshots in the user's Pictures folder.
    public static var standardFolder: URL {
        (FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Pictures")).appendingPathComponent("Screenshots", isDirectory: true)
    }

    public nonisolated func name(of folder: String?) -> String {
        guard let folder else { return standard.lastPathComponent }
        let name = FileManager.default.displayName(atPath: folder)
        return name.isEmpty ? folder : name
    }

    public func trash(_ path: String) async -> Bool {
        do {
            try FileManager.default.trashItem(at: URL(fileURLWithPath: path), resultingItemURL: nil)
            return true
        } catch {
            Log.capture.error("Could not move a capture to the Trash: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    @MainActor public func reveal(_ path: String) {
        let file = URL(fileURLWithPath: path)
        if FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.activateFileViewerSelecting([file])
        } else {
            NSWorkspace.shared.open(file.deletingLastPathComponent())
        }
    }

    public func save(_ png: Data, at date: Date, in folder: String?) async -> String? {
        let directory = folder.map { URL(fileURLWithPath: $0, isDirectory: true) } ?? standard
        do {
            // Not a chosen one: where a disk is missing, this would write into its empty place.
            if folder == nil { try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true) }
            for attempt in 1...999 {
                let path = directory.appendingPathComponent(CaptureFileName.name(at: date, attempt: attempt)).path
                if try Self.create(path, with: png) { return path }
            }
            Log.capture.error("Every name for a capture is taken")
        } catch {
            Log.capture.error("Could not save a capture: \(error.localizedDescription, privacy: .public)")
        }
        return nil
    }

    /// Returns false when a file of this name exists. Leaves nothing behind when writing fails.
    private static func create(_ path: String, with data: Data) throws -> Bool {
        let file = open(path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o644)
        guard file >= 0 else {
            if errno == EEXIST { return false }
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        let handle = FileHandle(fileDescriptor: file, closeOnDealloc: false)
        do {
            try handle.write(contentsOf: data)
            try handle.close()
            return true
        } catch {
            try? handle.close()
            unlink(path)
            throw error
        }
    }
}
