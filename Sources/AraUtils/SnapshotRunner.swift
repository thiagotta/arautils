import AppKit
import AraCore
import AraPlatform
import SwitcherCore
import SwitcherPlatform
import SwiftUI
import SwitcherUI

/// Renders every switcher state from fixtures to PNG files for design review.
/// Needs no permissions. Liquid Glass cannot be drawn offscreen, so the panel uses its opaque
/// background here; glass is checked in the running app.
@MainActor
enum SnapshotRunner {
    private static let screen = CGSize(width: 1512, height: 944)
    private static let margin: CGFloat = 48

    static func run(outputDirectory: String) -> Int32 {
        _ = NSApplication.shared
        // Outside a bundle the app has no icon of its own; use the one that ships in the bundle.
        if let icon = NSImage(contentsOfFile: "Resources/AppIcon.icns") { NSApp.applicationIconImage = icon }
        let directory = URL(fileURLWithPath: outputDirectory, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            FileHandle.standardError.write(Data("Cannot create \(outputDirectory): \(error.localizedDescription)\n".utf8))
            return 1
        }

        let cases: [(name: String, count: Int, selection: Int?, thumbnails: Bool)] = [
            ("empty", 0, nil, false), ("one", 1, 0, false), ("five", 5, 1, false), ("fourteen", 14, 9, false),
            ("forty", 40, 22, false), ("overflow", 160, 150, false),
            ("thumbs-one", 1, 0, true), ("thumbs-five", 5, 1, true), ("thumbs-fourteen", 14, 9, true),
            ("thumbs-forty", 40, 22, true),
            ("spaces-five", 5, 1, true), ("spaces-fourteen", 14, 9, true), ("spaces-forty", 40, 22, true),
            ("spaces-icons", 14, 1, false),
            ("controls-five", 5, 1, true), ("controls-spaces-five", 5, 2, true), ("acted-five", 5, 1, true),
            ("badges-five", 5, 1, true), ("badges-fourteen", 14, 9, true), ("badges-forty", 40, 22, true), ("badges-icons", 5, 1, false),
            ("apps-five", 5, 5, true), ("apps-icons", 5, 5, false), ("controls-apps-five", 5, 5, true),
            ("small-five", 5, 1, true), ("large-five", 5, 1, true), ("large-fourteen", 14, 9, true),
        ]
        // Icon Services loads artwork lazily; draw every fixture icon once so no snapshot catches
        // a placeholder.
        let scratch = directory.appendingPathComponent(".warmup.png")
        if let aqua = NSAppearance(named: .aqua) {
            _ = render(count: 16, selection: nil, thumbnails: false, appearance: aqua, to: scratch)
            _ = render(count: 16, selection: nil, thumbnails: false, search: ("report", []), appearance: aqua, to: scratch)
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
            try? FileManager.default.removeItem(at: scratch)
        }

        var written = 0
        for (appearanceName, suffix) in [(NSAppearance.Name.aqua, "light"), (.darkAqua, "dark")] {
            guard let appearance = NSAppearance(named: appearanceName) else { continue }
            for item in cases {
                let url = directory.appendingPathComponent("switcher-\(item.name)-\(suffix).png")
                if render(
                    count: item.count, selection: item.selection, thumbnails: item.thumbnails,
                    severalDesktops: item.name.contains("spaces"),
                    showsBadges: item.name.contains("badges") || item.name.contains("apps"), addsApps: item.name.contains("apps"),
                    showsControls: item.name.hasPrefix("controls"), isArmed: !item.name.hasPrefix("acted"),
                    size: item.name.hasPrefix("small") ? .small : item.name.hasPrefix("large") ? .large : .medium, appearance: appearance, to: url) {
                    print(url.path)
                    written += 1
                }
            }
        }
        for (appearanceName, suffix) in [(NSAppearance.Name.aqua, "light"), (.darkAqua, "dark")] {
            guard let appearance = NSAppearance(named: appearanceName) else { continue }
            for item in searches {
                let url = directory.appendingPathComponent("search-\(item.name)-\(suffix).png")
                if render(
                    count: item.count, selection: 1, thumbnails: item.pictures, search: (item.query, item.undecided), appearance: appearance, to: url
                ) {
                    print(url.path)
                    written += 1
                }
            }
        }
        for (appearanceName, suffix) in [(NSAppearance.Name.aqua, "light"), (.darkAqua, "dark")] {
            guard let appearance = NSAppearance(named: appearanceName) else { continue }
            let states = [
                ("needed", false, Permissions.ScreenRecording.missing), ("switching-only", true, .missing),
                ("restart", true, .allowedAfterRestart), ("all-granted", true, .allowed),
                ("no-shortcut", true, .allowed), ("other-switcher", false, .missing),
            ]
            for (name, accessibility, recording) in states {
                let url = directory.appendingPathComponent("onboarding-\(name)-\(suffix).png")
                if renderOnboarding(
                    accessibility: accessibility, running: accessibility && name != "no-shortcut",
                    otherSwitcher: name == "other-switcher" || name == "no-shortcut" ? "Other Switcher" : nil,
                    recording: recording, appearance: appearance, to: url) {
                    print(url.path)
                    written += 1
                }
            }
        }
        for (appearanceName, suffix) in [(NSAppearance.Name.aqua, "light"), (.darkAqua, "dark")] {
            guard let appearance = NSAppearance(named: appearanceName) else { continue }
            let url = directory.appendingPathComponent("menubar-off-on-\(suffix).png")
            if renderMenuBarIcons(appearance: appearance, to: url) {
                print(url.path)
                written += 1
            }
            let iconURL = directory.appendingPathComponent("app-icon-\(suffix).png")
            if renderAppIcon(appearance: appearance, to: iconURL) {
                print(iconURL.path)
                written += 1
            }
        }
        for (appearanceName, suffix) in [(NSAppearance.Name.aqua, "light"), (.darkAqua, "dark")] {
            guard let appearance = NSAppearance(named: appearanceName) else { continue }
            written += renderSettingsWindow(appearance: appearance, suffix: suffix, in: directory)
            for (name, view) in settingsStates() {
                let url = directory.appendingPathComponent("settings-\(name)-\(suffix).png")
                if renderHosted(view, appearance: appearance, to: url) {
                    print(url.path)
                    written += 1
                }
            }
        }
        return written == (cases.count + searches.count) * 2 + 16 + (settingsStates().count + SettingsCategory.allCases.count) * 2 ? 0 : 1
    }

    /// Searches among the fixtures. The browsers are those whose tabs are missing.
    private static let searches: [(name: String, query: String, count: Int, pictures: Bool, undecided: [String])] = [
        ("start-one", "", 1, true, []), ("start", "", 5, true, []), ("start-many", "", 40, true, ["Safari"]),
        ("start-none", "", 0, true, []), ("windows", "in", 14, true, []), ("both", "report", 14, true, ["Safari", "Google Chrome"]),
        ("tabs", "example", 14, true, []), ("icons", "re", 14, false, []), ("apps", "m", 5, true, []), ("many", "a", 40, true, []), ("nothing", "xyzzy", 14, true, ["Safari"]),
    ]

    private static func settingsStates() -> [(String, AnyView)] {
        func general(_ login: LoginItem = LoginItem(), icon: Bool = true) -> AnyView {
            let store = SettingsStore(defaults: nil)
            store.showsMenuBarIcon = icon
            return page(.general, store, login: login)
        }
        func page(
            _ category: SettingsCategory, _ store: SettingsStore, _ recorder: ShortcutRecorder = ShortcutRecorder(),
            login: LoginItem = LoginItem(), browsers: BrowserAccess = BrowserAccess()
        ) -> AnyView {
            let navigation = SettingsNavigation()
            navigation.category = category
            // What the window has beside the sidebar and below the title bar.
            return AnyView(
                SettingsDetail(navigation: navigation, store: store, recorder: recorder, login: login, browsers: browsers)
                    .frame(width: SettingsWindowController.size.width - SettingsWindowController.sidebarWidth, height: SettingsWindowController.size.height - 52)
            )
        }
        func switcher(
            _ category: SettingsCategory = .shortcuts, _ recorder: ShortcutRecorder = ShortcutRecorder(),
            browsers: BrowserAccess = BrowserAccess(entries: allowedBrowsers),
            _ change: (inout SwitcherSettings) -> Void = { _ in }
        ) -> AnyView {
            let store = SettingsStore(defaults: nil)
            change(&store.switcher)
            return page(category, store, recorder, browsers: browsers)
        }
        // Offscreen there is no bundle with the guard in it.
        func withTakeover() -> ShortcutRecorder {
            var system = ShortcutRecorder.System()
            system.replaceable = { [KeyCombo(keyCode: KeyCode.tab, modifiers: .command)] }
            return ShortcutRecorder(system: system)
        }
        let controlTab = KeyCombo(keyCode: KeyCode.tab, modifiers: .control)
        func recorder(withSystemShortcut keyCode: UInt32) -> ShortcutRecorder {
            var system = ShortcutRecorder.System()
            system.replaceable = { [] }
            system.shortcuts = { [KeyCombo(keyCode: keyCode, modifiers: .control)] }
            return ShortcutRecorder(system: system)
        }
        return [
            ("general", general()),
            ("general-changed", general(LoginItem(state: .on), icon: false)),
            ("general-approval", general(LoginItem(state: .needsApproval))),
            ("shortcuts", switcher()),
            ("shortcuts-changed", switcher(.shortcuts, withTakeover()) {
                $0.setShortcut(KeyCombo(keyCode: KeyCode.tab, modifiers: .command), for: .allWindows)
                $0.setShortcut(KeyCombo(keyCode: 50, modifiers: .option), for: .activeApp)
            }),
            ("shortcuts-recording", switcher(.shortcuts, ShortcutRecorder(recording: .allWindows))),
            ("shortcuts-recording-held", switcher(.shortcuts, ShortcutRecorder(recording: .allWindows, held: [.control, .option]))),
            ("shortcuts-refused", switcher(.shortcuts, ShortcutRecorder(
                recording: .allWindows, refusal: "Include ⌘, ⌥ or ⌃. The switcher stays open while you hold it."
            ))),
            ("shortcuts-refused-optional", switcher(.shortcuts, ShortcutRecorder(
                recording: .activeApp, refusal: "⌥⇥ is already used for all windows."
            ))),
            ("shortcuts-conflict", switcher(.shortcuts, recorder(withSystemShortcut: KeyCode.tab)) { $0.setShortcut(controlTab, for: .allWindows) }),
            ("shortcuts-contested", switcher(.shortcuts, recorder(withSystemShortcut: KeyCode.leftArrow)) { $0.setShortcut(controlTab, for: .allWindows) }),
            ("shortcuts-off", switcher(.shortcuts, recorderWhileOff())),
            ("shortcuts-no-permission", switcher(.shortcuts, recorderWhileOff(needsPermission: true))),
            ("general-no-permission", switcher(.general, recorderWhileOff(needsPermission: true))),
            ("windows", switcher(.windows)),
            ("windows-changed", switcher(.windows) {
                $0.size = .large
                $0.showDelay = 0
                $0.filter.showsMinimized = false
            }),
            ("windows-off", switcher(.windows, recorderWhileOff())),
            ("search", switcher(.search)),
            ("search-browsers", switcher(.search, browsers: BrowserAccess(entries: browserStates))),
            ("search-off", switcher(.search) { $0.findsTabs = false }),
            ("search-no-browsers", switcher(.search, browsers: BrowserAccess())),
            ("exceptions", switcher(.exceptions)),
            ("exceptions-some", switcher(.exceptions) {
                $0.exceptions = [
                    AppException(bundleID: "com.apple.finder", name: "Finder"),
                    AppException(bundleID: "com.example.remote", name: "A Remote Desktop With a Long Name", treatment: .turnsShortcutsOff),
                ]
            }),
            ("exceptions-many", switcher(.exceptions) {
                $0.exceptions = (1...14).map { AppException(bundleID: "com.example.app\($0)", name: "App \($0)") }
            }),
        ]
    }

    private static let allowedBrowsers: [BrowserAccess.Entry] = [
        .init(bundleID: "com.google.Chrome", name: "Google Chrome", permission: .allowed),
        .init(bundleID: "com.apple.Safari", name: "Safari", permission: .allowed),
    ]
    private static let browserStates: [BrowserAccess.Entry] = [
        .init(bundleID: "com.brave.Browser", name: "Brave Browser", permission: .notRunning),
        .init(bundleID: "com.google.Chrome", name: "Google Chrome", permission: .refused),
        .init(bundleID: "org.chromium.Chromium", name: "Chromium", permission: .undecided),
        .init(bundleID: "com.apple.Safari", name: "Safari", permission: .allowed),
    ]

    private static func recorderWhileOff(needsPermission: Bool = false) -> ShortcutRecorder {
        let recorder = ShortcutRecorder()
        recorder.offReason = { needsPermission ? "Accessibility is not allowed." : "⌥⇥ is not available. Choose another shortcut for all windows." }
        recorder.needsPermission = { needsPermission }
        return recorder
    }

    /// The whole window at each page.
    private static func renderSettingsWindow(appearance: NSAppearance, suffix: String, in directory: URL) -> Int {
        let controller = SettingsWindowController(
            store: SettingsStore(defaults: nil), recorder: ShortcutRecorder(), browsers: BrowserAccess(entries: allowedBrowsers),
            windows: AppWindows(setInDock: { _ in }), showPermissions: {}
        )
        controller.window.appearance = appearance
        var written = 0
        for category in SettingsCategory.allCases {
            controller.select(category)
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
            guard let frame = controller.window.contentView?.superview,
                  let bitmap = frame.bitmapImageRepForCachingDisplay(in: frame.bounds) else { continue }
            frame.cacheDisplay(in: frame.bounds, to: bitmap)
            let url = directory.appendingPathComponent("window-settings-\(category)-\(suffix).png")
            guard let png = bitmap.representation(using: .png, properties: [:]), (try? png.write(to: url)) != nil else { continue }
            print(url.path)
            written += 1
        }
        return written
    }

    private static func renderHosted(_ view: some View, appearance: NSAppearance, to url: URL) -> Bool {
        let hosted = NSHostingView(rootView: view)
        let frame = NSRect(origin: .zero, size: hosted.fittingSize)
        let host = WindowBackgroundView(frame: frame)
        hosted.frame = frame
        host.addSubview(hosted)
        // Views that measure themselves settle on their size only after a first layout.
        hosted.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        let settled = NSRect(origin: .zero, size: hosted.fittingSize)
        host.frame = settled
        hosted.frame = settled
        return write(host, appearance: appearance, to: url)
    }

    /// The app icon at the sizes of lists, the Dock and windows. The grey plate macOS may add to a
    /// built app's icon does not show here.
    private static func renderAppIcon(appearance: NSAppearance, to url: URL) -> Bool {
        let host = WindowBackgroundView(frame: NSRect(x: 0, y: 0, width: 300, height: 144))
        var x: CGFloat = 8
        for side: CGFloat in [16, 32, 64, 128] {
            let icon = NSImageView(frame: NSRect(x: x, y: 8, width: side, height: side))
            icon.imageScaling = .scaleProportionallyUpOrDown
            icon.image = NSApp.applicationIconImage
            host.addSubview(icon)
            x += side + 12
        }
        return write(host, appearance: appearance, to: url)
    }

    /// The off icon, then the on icon, at menu bar size and four times as large.
    private static func renderMenuBarIcons(appearance: NSAppearance, to url: URL) -> Bool {
        let host = WindowBackgroundView(frame: NSRect(x: 0, y: 0, width: 260, height: 88))
        for (index, running) in [false, true].enumerated() {
            for (frame, scale) in [
                (NSRect(x: 10 + index * 36, y: 32, width: 32, height: 24), CGFloat(1)),
                (NSRect(x: 92 + index * 84, y: 8, width: 72, height: 72), 4),
            ] {
                let icon = NSImageView(frame: frame)
                let image = MenuBarIcon.image(switcherRunning: running, in: URL(fileURLWithPath: "Resources"))
                image?.size = NSSize(width: MenuBarIcon.size.width * scale, height: MenuBarIcon.size.height * scale)
                icon.image = image
                icon.contentTintColor = .labelColor
                host.addSubview(icon)
            }
        }
        return write(host, appearance: appearance, to: url)
    }

    private static func write(_ host: NSView, appearance: NSAppearance, to url: URL) -> Bool {
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = appearance
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        host.displayIfNeeded()
        guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return false }
        host.cacheDisplay(in: host.bounds, to: bitmap)
        guard let png = bitmap.representation(using: .png, properties: [:]) else { return false }
        return (try? png.write(to: url)) != nil
    }

    private static func renderOnboarding(accessibility: Bool, running: Bool, otherSwitcher: String?, recording: Permissions.ScreenRecording, appearance: NSAppearance, to url: URL) -> Bool {
        let hosted = NSHostingView(rootView: OnboardingContent(
            accessibilityGranted: accessibility, isSwitcherRunning: running,
            shortcut: SwitcherSettings.defaultShortcut, otherSwitcher: otherSwitcher,
            screenRecording: recording,
            requestAccessibility: {}, requestScreenRecording: {}, restart: {}, retry: {}, changeShortcut: {}, quitOtherSwitcher: {}
        ))
        let frame = NSRect(origin: .zero, size: hosted.fittingSize)
        let host = WindowBackgroundView(frame: frame)
        hosted.frame = frame
        host.addSubview(hosted)
        let window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.appearance = appearance
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        host.displayIfNeeded()
        guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return false }
        host.cacheDisplay(in: host.bounds, to: bitmap)
        guard let png = bitmap.representation(using: .png, properties: [:]) else { return false }
        return (try? png.write(to: url)) != nil
    }

    private static func render(count: Int, selection: Int?, thumbnails: Bool, severalDesktops: Bool = false,
        showsBadges: Bool = false, addsApps: Bool = false, showsControls: Bool = false, isArmed: Bool = true, size tileSize: SwitcherSettings.Size = .medium,
        search: (query: String, undecided: [String])? = nil, appearance: NSAppearance, to url: URL) -> Bool {
        let content = SwitcherContentView(backgroundStyle: .opaque, metrics: TileMetrics(size: tileSize), icon: SwitcherFixtures.icon)
        var windows = severalDesktops ? SwitcherFixtures.windowsOnSeveralDesktops(count) : SwitcherFixtures.windows(count)
        if addsApps { windows += SwitcherFixtures.appsWithoutWindows }
        if showsBadges {
            content.setBadges(SwitcherFixtures.badges)
        } else if severalDesktops, showsControls {
            // The README's picture, with the one badge everybody knows.
            content.setBadges([1: "3"])
        }
        var size = content.show(
            items: windows, selection: selection,
            thumbnails: thumbnails ? SwitcherFixtures.thumbnails(for: windows) : nil, visibleSize: screen
        )
        content.setArmed(isArmed)
        if let search {
            size = content.beginSearch(includesTabs: true, maximumHeight: (screen.height + size.height) / 2 + content.searchFieldSpace - screen.height * 0.1)
            if !search.query.isEmpty {
                let results = WindowSearch.run(search.query, windows: windows, apps: count < 6 ? SwitcherFixtures.appsWithoutWindows : [], tabs: SwitcherFixtures.tabs)
                content.setSearchText(search.query)
                size = content.show(results, selection: results.best)
            }
            if !search.undecided.isEmpty { size = content.offerTabs(of: search.undecided) }
        }
        if showsControls { content.showControls(on: selection) }

        let canvasFrame = NSRect(x: 0, y: 0, width: size.width + 2 * margin, height: size.height + 2 * margin)
        let canvas = BackdropView(frame: canvasFrame)
        content.setFrameOrigin(NSPoint(x: margin, y: margin))
        canvas.addSubview(content)

        // An offscreen window gives the views a backing scale and an appearance to resolve colours in.
        let window = NSWindow(contentRect: canvasFrame, styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = appearance
        window.contentView = canvas
        canvas.layoutSubtreeIfNeeded()
        canvas.displayIfNeeded()

        guard let bitmap = canvas.bitmapImageRepForCachingDisplay(in: canvas.bounds) else { return false }
        canvas.cacheDisplay(in: canvas.bounds, to: bitmap)
        guard let png = bitmap.representation(using: .png, properties: [:]) else { return false }
        return (try? png.write(to: url)) != nil
    }
}

/// Stands in for a window's own background.
private final class WindowBackgroundView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSColor.windowBackgroundColor.setFill()
        bounds.fill()
    }
}

/// Stands in for a desktop behind the panel.
private final class BackdropView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let colors = dark
            ? [NSColor(calibratedRed: 0.10, green: 0.12, blue: 0.22, alpha: 1), NSColor(calibratedRed: 0.28, green: 0.14, blue: 0.30, alpha: 1)]
            : [NSColor(calibratedRed: 0.62, green: 0.78, blue: 0.95, alpha: 1), NSColor(calibratedRed: 0.95, green: 0.80, blue: 0.72, alpha: 1)]
        NSGradient(colors: colors)?.draw(in: bounds, angle: 35)
    }
}

/// Prints what the app can and cannot do on this machine.
@MainActor
enum Diagnostics {
    static func run() -> Int32 {
        print("AraUtils diagnostics")
        if !LaunchIdentity.isOwn {
            print("  ! Started from another app's shell: the permissions below are that app's, not AraUtils'.")
            print("    Use scripts/diagnose.sh instead.")
        }
        print("  Accessibility granted: \(AXIsProcessTrusted())")
        print("  Screen Recording granted: \(CGPreflightScreenCaptureAccess())")
        var allAvailable = true
        for symbol in PrivateSymbols.report {
            print("  \(symbol.available ? "✓" : "✗") \(symbol.name)")
            allAvailable = allAvailable && symbol.available
        }
        // The first census includes connecting to the WindowServer, which the app does only once.
        var times: [TimeInterval] = []
        var census: WindowCensus?
        for _ in 0..<6 {
            let start = ProcessInfo.processInfo.systemUptime
            census = SpaceService.census(notBefore: start)?.census
            times.append((ProcessInfo.processInfo.systemUptime - start) * 1000)
        }
        if let census {
            let visible = census.windows.values.filter(\.isVisible)
            let elsewhere = visible.filter { census.layout.otherSpace(for: $0.spaces) != nil }
            let format = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(1))
            print("  Spaces: \(census.layout.all.count), showing \(census.layout.showing.count)")
            print("  Visible windows: \(visible.count), on other Spaces \(elsewhere.count); kept but not visible \(census.windows.count - visible.count)")
            print("  Window census: first \(times[0].formatted(format)) ms, then at most \((times.dropFirst().max() ?? 0).formatted(format)) ms")
        } else {
            print("  ✗ Spaces: no answer, so only the current Space is listed")
            allAvailable = false
        }
        return allAvailable ? 0 : 1
    }
}
