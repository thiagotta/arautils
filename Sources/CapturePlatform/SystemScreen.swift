import AppKit
import AraCore
import CaptureCore
@preconcurrency import ScreenCaptureKit

/// The screen of this Mac.
@MainActor
public final class SystemScreen: ScreenReading {
    private let freezer = ScreenFreezer()

    public init() {}

    public var displays: [DisplaySnapshot] { ScreenFreezer.displays() }

    public var pointer: CGPoint {
        let location = NSEvent.mouseLocation
        return CGPoint(x: location.x, y: (NSScreen.screens.first?.frame.height ?? 0) - location.y)
    }

    public func freeze(_ displays: [DisplaySnapshot]) async throws -> [FrozenDisplay] { try await freezer.freeze(displays) }
    public func windows() async -> [ScreenWindow]? { await WindowList.read() }
    public func picture(ofWindow id: UInt32) async -> CapturedPicture? { await WindowPicture.take(of: id) }

    public func movePointer(to point: CGPoint) {
        CGWarpMouseCursorPosition(point)
        // Otherwise the mouse is ignored for a moment after the move.
        CGAssociateMouseAndMouseCursorPosition(1)
    }

    /// Waits until the menu a capture was started from has left the screen, which it does after its
    /// command has run.
    public func menuHasClosed() async {
        for _ in 0..<25 where await WindowList.hasOwnMenu() { try? await Task.sleep(for: .milliseconds(20)) }
    }
}

enum WindowList {
    @concurrent
    static func read() async -> [ScreenWindow]? {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return nil
        }
        return list.compactMap { entry in
            guard let id = entry[kCGWindowNumber as String] as? UInt32, let level = entry[kCGWindowLayer as String] as? Int,
                  let bounds = entry[kCGWindowBounds as String] as? NSDictionary, let frame = CGRect(dictionaryRepresentation: bounds)
            else { return nil }
            return ScreenWindow(id: id, frame: frame, level: level, alpha: entry[kCGWindowAlpha as String] as? Double ?? 1)
        }
    }

    @concurrent
    static func hasOwnMenu() async -> Bool {
        let own = ProcessInfo.processInfo.processIdentifier, level = Int(CGWindowLevelForKey(.popUpMenuWindow))
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        return list.contains { $0[kCGWindowOwnerPID as String] as? Int32 == own && $0[kCGWindowLayer as String] as? Int == level }
    }
}

enum WindowPicture {
    /// The window without its shadow, and whole even when others cover it.
    @concurrent
    static func take(of id: UInt32) async -> CapturedPicture? {
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
            guard let window = content.windows.first(where: { $0.windowID == id }) else { return nil }
            let filter = SCContentFilter(desktopIndependentWindow: window)
            let scale = CGFloat(filter.pointPixelScale), size = filter.contentRect.size
            guard scale > 0, size.width >= 1, size.height >= 1 else { return nil }
            let configuration = SCScreenshotConfiguration()
            configuration.showsCursor = false
            configuration.ignoreShadows = true
            configuration.dynamicRange = .sdr
            configuration.width = Int((size.width * scale).rounded())
            configuration.height = Int((size.height * scale).rounded())
            let output = try await SCScreenshotManager.captureScreenshot(contentFilter: filter, configuration: configuration)
            return output.sdrImage.map { CapturedPicture(image: $0, scale: scale) }
        } catch {
            Log.capture.error("Could not capture a window alone: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }
}
