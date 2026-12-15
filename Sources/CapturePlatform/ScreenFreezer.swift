import AppKit
import AraCore
import CaptureCore
@preconcurrency import ScreenCaptureKit

/// Takes one picture of each display, all at the same moment or as close to it as macOS allows.
public struct ScreenFreezer: Sendable {
    public enum Failure: Error { case noPicture, noDisplay }

    public init() {}

    /// The displays as they are now.
    @MainActor
    public static func displays() -> [DisplaySnapshot] {
        // The first screen has the origin; AppKit counts upwards from its lower left corner.
        let height = NSScreen.screens.first?.frame.height ?? 0
        return NSScreen.screens.compactMap { screen in
            guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return nil }
            let frame = screen.frame
            return DisplaySnapshot(
                id: id.uint32Value, frame: CGRect(x: frame.minX, y: height - frame.maxY, width: frame.width, height: frame.height),
                scale: screen.backingScaleFactor
            )
        }
    }

    /// One picture for each of these displays. Fails as a whole when one of them fails: a display
    /// that stays live among frozen ones would look like a bug.
    @concurrent
    public func freeze(_ displays: [DisplaySnapshot]) async throws -> [FrozenDisplay] {
        guard !displays.isEmpty else { throw Failure.noDisplay }
        return try await withThrowingTaskGroup(of: FrozenDisplay.self) { group in
            for display in displays {
                group.addTask { FrozenDisplay(display: display, image: try await Self.picture(of: display)) }
            }
            var found: [UInt32: FrozenDisplay] = [:]
            for try await frozen in group { found[frozen.display.id] = frozen }
            return displays.compactMap { found[$0.id] }
        }
    }

    private static func picture(of display: DisplaySnapshot) async throws -> CGImage {
        let configuration = SCScreenshotConfiguration()
        // On by default.
        configuration.showsCursor = false
        configuration.dynamicRange = .sdr
        configuration.width = Int((display.frame.width * display.scale).rounded())
        configuration.height = Int((display.frame.height * display.scale).rounded())
        let output = try await SCScreenshotManager.captureScreenshot(rect: display.frame, configuration: configuration)
        guard let image = output.sdrImage else { throw Failure.noPicture }
        return image
    }
}
