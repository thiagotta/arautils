import AppKit
import LayoutCore

/// Displays and window frames in the coordinates `LayoutCore` uses: from the top left of the
/// primary display, y growing downwards.
public enum LayoutScreens {
    /// The displays as they are now.
    @MainActor
    public static func current() -> [LayoutScreen] {
        let screens = NSScreen.screens
        guard let primary = screens.first else { return [] }
        return screens.map { screen in
            let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
            return convert(id: id, frame: screen.frame, visible: screen.visibleFrame, primaryHeight: primary.frame.height)
        }
    }

    /// Turns AppKit's frames, measured from the bottom left of the primary display, around.
    public static func convert(id: UInt32, frame: CGRect, visible: CGRect, primaryHeight: CGFloat) -> LayoutScreen {
        func flip(_ rect: CGRect) -> CGRect {
            CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
        }
        return LayoutScreen(id: id, frame: flip(frame), usable: flip(visible))
    }

    /// AppKit's frame for a frame in layout coordinates, for AraUtils' own windows.
    @MainActor
    public static func appKitFrame(_ frame: CGRect) -> CGRect {
        let height = NSScreen.screens.first?.frame.height ?? 0
        return CGRect(x: frame.minX, y: height - frame.maxY, width: frame.width, height: frame.height)
    }

    /// The layout frame of an AppKit frame.
    @MainActor
    public static func layoutFrame(_ frame: CGRect) -> CGRect { appKitFrame(frame) }

    /// Where windows are, from the WindowServer. About half a millisecond, and it cannot hang as
    /// asking an app can.
    public static func frames(of windows: [UInt32]) -> [UInt32: CGRect] {
        var numbers = windows.map { UnsafeRawPointer(bitPattern: UInt($0)) }
        guard let list = CFArrayCreate(nil, &numbers, numbers.count, nil),
              let descriptions = CGWindowListCreateDescriptionFromArray(list) as? [[String: Any]]
        else { return [:] }
        return descriptions.reduce(into: [:]) { frames, window in
            guard let number = window[kCGWindowNumber as String] as? UInt32,
                  let dictionary = window[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: dictionary)
            else { return }
            frames[number] = frame
        }
    }
}
