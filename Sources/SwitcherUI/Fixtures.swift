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

    /// Ordinary windows plus the awkward ones: tall, square, full-display and ultra-wide.
    private static let sizes: [CGSize] = [
        CGSize(width: 920, height: 600), CGSize(width: 1280, height: 800), CGSize(width: 420, height: 760),
        CGSize(width: 1512, height: 944), CGSize(width: 700, height: 700), CGSize(width: 2560, height: 700),
        CGSize(width: 840, height: 1000), CGSize(width: 1000, height: 620),
    ]

    /// Drawn stand-ins for window captures. Every fifth window has none, as when a capture failed
    /// or has not arrived yet.
    public static func thumbnails(for windows: [WindowSnapshot]) -> [WindowID: CGImage] {
        var images: [WindowID: CGImage] = [:]
        for (index, window) in windows.enumerated() where index % 5 != 4 && !window.isApp {
            images[window.id] = drawWindow(size: window.size, variant: index)
        }
        return images
    }

    private static func drawWindow(size: CGSize, variant: Int) -> CGImage? {
        let height: CGFloat = 224
        let width = (height * size.width / size.height).rounded()
        guard let context = CGContext(
            data: nil, width: Int(width), height: Int(height), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        // White, dark and tinted windows, because each can blend into a panel in its own way.
        let dark = variant % 3 == 1
        let paper = dark ? CGColor(gray: 0.13, alpha: 1) : CGColor(gray: 1, alpha: 1)
        let ink = dark ? CGColor(gray: 0.8, alpha: 0.5) : CGColor(gray: 0.2, alpha: 0.35)
        let bar = dark ? CGColor(gray: 0.2, alpha: 1) : CGColor(gray: 0.95, alpha: 1)
        context.setFillColor(paper)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(bar)
        context.fill(CGRect(x: 0, y: height - 22, width: width, height: 22))
        if variant % 2 == 0 { context.fill(CGRect(x: 0, y: 0, width: width * 0.24, height: height)) }
        for (offset, color) in [(0, (1.0, 0.37, 0.34)), (1, (1.0, 0.74, 0.18)), (2, (0.16, 0.78, 0.25))] {
            context.setFillColor(CGColor(red: color.0, green: color.1, blue: color.2, alpha: 1))
            context.fillEllipse(in: CGRect(x: 8 + CGFloat(offset) * 12, y: height - 15, width: 8, height: 8))
        }
        context.setFillColor(ink)
        let left = variant % 2 == 0 ? width * 0.28 : 12
        for line in 0..<11 {
            let length = (width - left - 12) * (0.45 + 0.5 * CGFloat((line * 7 + variant * 3) % 10) / 10)
            context.fill(CGRect(x: left, y: height - 42 - CGFloat(line) * 16, width: length, height: 5))
        }
        return context.makeImage()
    }

    /// The same windows spread over several desktops; full-screen ones are on their own Space.
    public static func windowsOnSeveralDesktops(_ count: Int) -> [WindowSnapshot] {
        windows(count).enumerated().map { index, window in
            var window = window
            if window.isFullscreen {
                window.otherSpace = .fullscreen
            } else if index % 3 != 0 {
                window.otherSpace = .desktop(index % 4 == 2 ? 12 : 2)
            }
            // A narrow tile with a state badge as well, which leaves room for the number only.
            if index == 2 { window.isAppHidden = true }
            return window
        }
    }

    public static func windows(_ count: Int) -> [WindowSnapshot] {
        (0..<count).map { index in
            let app = apps[index % apps.count]
            return WindowSnapshot(
                id: WindowID(UInt32(1000 + index)), pid: Int32(index % apps.count), appName: app.name,
                title: titles[index % titles.count], size: sizes[index % sizes.count],
                isMinimized: index % 7 == 3, isAppHidden: index % 11 == 5, isFullscreen: index % 13 == 8
            )
        }
    }

    /// What the Dock could say about the apps above: short, a symbol, long and too long.
    public static let badges: [Int32: String] = [0: "!", 1: "3", 3: "12", 4: "1204", 5: "Updating"]

    /// Apps that run without a window; they are other ones than those of the first five windows.
    public static let appsWithoutWindows: [WindowSnapshot] = (5..<apps.count).map {
        WindowSnapshot(app: AppFacts(pid: Int32($0), name: apps[$0].name, isHidden: $0 == 6))
    }

    /// Tabs of made-up pages, in the browser that stands at the end of the apps.
    public static let tabs: [BrowserTab] = [
        ("Release notes — Example Project", "https://www.example.com/project/releases"),
        ("Reports", "https://reports.example.org/quarterly/2026?view=summary&section=all"),
        ("A report with a very long title that goes on well past the width of the panel, to see where it is cut off", "https://news.example.net/2026/12/a-report-with-a-very-long-address/that-does-not-fit-either/because-it-goes-on-and-on-and-on"),
        ("", "https://example.com/report"),
        ("日本語のページ report", "https://example.jp/"),
        ("Weather", "https://weather.example.com/report/today"),
    ].enumerated().map { index, page in
        BrowserTab(
            pid: Int32(apps.count), browserName: "Safari", bundleID: "com.apple.Safari", browserWindow: .number(1), window: nil,
            position: index + 1, title: page.0, address: page.1
        )
    }

    @MainActor public static func icon(pid: Int32) -> NSImage? {
        if Int(pid) == apps.count {
            let browser = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Safari")?.resolvingSymlinksInPath()
            return browser.map { NSWorkspace.shared.icon(forFile: $0.path) }
        }
        let app = apps[Int(pid) % apps.count]
        return NSWorkspace.shared.icon(forFile: app.path)
    }
}
