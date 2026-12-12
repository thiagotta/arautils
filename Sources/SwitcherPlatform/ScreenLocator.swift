import AppKit
import SwitcherCore

/// Finds out which screen windows are on.
///
/// Asks the WindowServer at the moment the shortcut is pressed. That takes about half a millisecond
/// and, unlike asking an app, cannot hang; following every window that moves would cost more.
@MainActor
public final class ScreenLocator: ScreenLocating {
    public init() {}

    public func windowsOnActiveScreen(among windows: [WindowID]) -> Set<WindowID>? {
        let screens = NSScreen.screens
        guard screens.count > 1, !windows.isEmpty, let active = NSScreen.main.flatMap(Self.displayID) else { return nil }
        let displays = screens.compactMap(Self.displayID)
        // Window positions are measured from the top left of the first display, as these are.
        let bounds = displays.map(CGDisplayBounds)

        var here: Set<WindowID> = []
        var located = 0
        for (window, frame) in Self.frames(of: windows) {
            guard let index = ScreenGeometry.screen(holding: frame, among: bounds) else { continue }
            located += 1
            if displays[index] == active { here.insert(window) }
        }
        return located > 0 ? here : nil
    }

    /// Where windows are, measured from the top left of the first display.
    nonisolated static func frames(of windows: [WindowID]) -> [WindowID: CGRect] {
        var numbers = windows.map { UnsafeRawPointer(bitPattern: UInt($0.raw)) }
        guard let list = CFArrayCreate(nil, &numbers, numbers.count, nil),
              let descriptions = CGWindowListCreateDescriptionFromArray(list) as? [[String: Any]]
        else { return [:] }
        return descriptions.reduce(into: [:]) { frames, window in
            guard let number = window[kCGWindowNumber as String] as? UInt32,
                  let dictionary = window[kCGWindowBounds as String] as? NSDictionary
            else { return }
            frames[WindowID(number)] = CGRect(dictionaryRepresentation: dictionary)
        }
    }

    private static func displayID(_ screen: NSScreen) -> CGDirectDisplayID? {
        screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }
}
