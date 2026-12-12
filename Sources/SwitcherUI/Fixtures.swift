import AppKit
import SwitcherCore

/// Deterministic sample content for the snapshot gallery and previews.
public enum SwitcherFixtures {
    private static let apps: [(name: String, path: String)] = [
        ("Finder", "/System/Library/CoreServices/Finder.app"),
        ("Mail", "/System/Applications/Mail.app"),
        ("Notes", "/System/Applications/Notes.app"),
        ("Calendar", "/System/Applications/Calendar.app"),
        ("Terminal", "/System/Applications/Utilities/Terminal.app"),
        ("Music", "/System/Applications/Music.app"),
        ("Preview", "/System/Applications/Preview.app"),
        ("Maps", "/System/Applications/Maps.app"),
    ]

    private static let titles = [
        "Downloads", "Inbox — 3 unread", "Shopping list", "December 2026", "zsh — 120×40", "Library",
        "Quarterly report (final) (2) — edited.pdf", "Directions to the airport", "",
        "A very long window title that goes on well past the width of any reasonable tile",
        "日本語のウィンドウ 🗂️", "Untitled", "Screenshots", "Drafts",
    ]

    public static func windows(_ count: Int) -> [WindowSnapshot] {
        (0..<count).map { index in
            let app = apps[index % apps.count]
            return WindowSnapshot(
                id: WindowID(UInt32(1000 + index)), pid: Int32(index % apps.count), appName: app.name,
                title: titles[index % titles.count],
                isMinimized: index % 7 == 3, isAppHidden: index % 11 == 5, isFullscreen: index % 13 == 8
            )
        }
    }

    @MainActor public static func icon(pid: Int32) -> NSImage? {
        let app = apps[Int(pid) % apps.count]
        return NSWorkspace.shared.icon(forFile: app.path)
    }
}
