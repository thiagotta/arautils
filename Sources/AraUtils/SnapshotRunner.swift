import AppKit
import AraCore
import AraPlatform
import CaptureCore
import CaptureUI
import LayoutCore
import SwitcherCore
import SwitcherPlatform
import SwiftUI
import SwitcherUI

/// Renders every surface from fixtures to PNG files for design review.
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
        let capturesExpected = renderCaptures(in: directory, written: &written)
        return written == capturesExpected + (cases.count + searches.count) * 2 + 16 + (settingsStates().count + SettingsCategory.allCases.count) * 2 ? 0 : 1
    }

    /// Searches among the fixtures. The browsers are those whose tabs are missing.
    private static let searches: [(name: String, query: String, count: Int, pictures: Bool, undecided: [String])] = [
        ("start-one", "", 1, true, []), ("start", "", 5, true, []), ("start-many", "", 40, true, ["Safari"]),
        ("start-none", "", 0, true, []), ("windows", "in", 14, true, []), ("both", "report", 14, true, ["Safari", "Google Chrome"]),
        ("tabs", "example", 14, true, []), ("icons", "re", 14, false, []), ("apps", "m", 5, true, []), ("many", "a", 40, true, []), ("nothing", "xyzzy", 14, true, ["Safari"]),
    ]

    /// Returns how many there should be.
    private static func renderCaptures(in directory: URL, written: inout Int) -> Int {
        var expected = 0
        func count(_ isWritten: Bool, _ url: URL) {
            expected += 1
            guard isWritten else { return }
            print(url.path)
            written += 1
        }
        for (name, highlight, magnifier) in CaptureFixtures.highlights {
            for (isDark, hasContrast, scale, suffix) in [
                (false, false, 2.0, "light"), (true, false, 2, "dark"), (false, true, 2, "contrast"), (false, false, 1, "1x"),
            ] {
                // Only these have something that changes.
                if hasContrast, !["dragging", "window", "magnifier", "adjusting"].contains(name) { continue }
                if scale == 1, !["magnifier", "magnifier-dragging"].contains(name) { continue }
                let url = directory.appendingPathComponent("capture-\(name)-\(suffix).png")
                let image = CaptureFixtures.overlay(highlight, magnifier: magnifier, darkScreen: isDark, increasedContrast: hasContrast, scale: CGFloat(scale))
                let png = image.flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) }
                count(png.map { (try? $0.write(to: url)) != nil } ?? false, url)
            }
        }
        let folder = "Screenshots"
        let notices: [(String, CaptureNotice, CGSize?)] = [
            ("wide", .copied, CGSize(width: 200, height: 24)), ("tall", .copied, CGSize(width: 30, height: 120)),
            ("tiny", .copied, CGSize(width: 4, height: 4)), ("screen", .copied, CGSize(width: 184, height: 120)),
            ("saved", .saved(folder: folder), CGSize(width: 200, height: 112)),
            ("both", .copiedAndSaved(folder: folder), CGSize(width: 90, height: 60)),
            ("long-folder", .copiedAndSaved(folder: "A folder with quite a long name for pictures"), CGSize(width: 200, height: 112)),
            ("copied-instead", .copiedInstead(folder: folder), nil), ("not-saved", .copiedNotSaved(folder: folder), nil),
            ("not-copied", .notCopied, nil), ("saved-not-copied", .savedNotCopied(folder: folder), nil), ("lost", .lost, nil),
            ("failed", .captureFailed, nil), ("previous-gone", .previousAreaGone, nil),
            ("text", .copiedText(lines: 3), CGSize(width: 200, height: 60)),
            ("code", .copiedCode("https://example.com/a/rather/long/address/for/a/code"), CGSize(width: 80, height: 80)),
            ("no-text", .noText, nil), ("not-read", .notRead, nil),
        ]
        for (appearanceName, suffix) in [(NSAppearance.Name.aqua, "light"), (.darkAqua, "dark")] {
            guard let appearance = NSAppearance(named: appearanceName) else { continue }
            // Under the pointer: the buttons of a capture copied, saved, or both; a tiny one.
            let hovered: [(String, CaptureNotice, CGSize?, Bool?, Bool)] = [
                ("buttons-copied", .copied, CGSize(width: 200, height: 112), false, true),
                ("buttons-saved", .saved(folder: folder), CGSize(width: 200, height: 112), true, false),
                ("buttons-both", .copiedAndSaved(folder: folder), CGSize(width: 90, height: 60), true, true),
                ("buttons-tiny", .copied, CGSize(width: 4, height: 4), false, true),
                ("buttons-tall", .saved(folder: folder), CGSize(width: 30, height: 120), true, false),
            ]
            for (name, notice, size, saved, copied) in notices.map({ ($0.0, $0.1, $0.2, Bool?.none, true) }) + hovered {
                let view = CaptureFixtures.notice(notice, preview: size, buttons: saved, copied: copied)
                let canvas = BackdropView(frame: NSRect(x: 0, y: 0, width: view.frame.width + 48, height: view.frame.height + 48))
                view.setFrameOrigin(NSPoint(x: 24, y: 24))
                canvas.addSubview(view)
                let url = directory.appendingPathComponent("notice-\(name)-\(suffix).png")
                count(write(canvas, appearance: appearance, to: url), url)
            }
            // A drop zone's preview: the left half of a small screen, over the backdrop.
            do {
                let canvas = BackdropView(frame: NSRect(x: 0, y: 0, width: 480, height: 300))
                let zone = DropZonePreview.view(size: CGSize(width: 232, height: 276))
                zone.setFrameOrigin(NSPoint(x: 12, y: 12))
                canvas.addSubview(zone)
                let url = directory.appendingPathComponent("drop-zone-\(suffix).png")
                count(write(canvas, appearance: appearance, to: url), url)
            }
            // The editor window with its toolbar, drawn off screen.
            for (name, crop, selected, typing, cropping) in [
                ("editor", false, true, false, false), ("editor-cropped", true, false, false, false),
                ("editor-cropping", false, false, false, true), ("editor-typing", false, false, true, false),
                ("editor-grown", false, false, false, false), ("editor-annotations", false, false, false, false),
            ] {
                guard let window = CaptureFixtures.editor(crop: crop, selected: selected, typing: typing, cropping: cropping, grown: name == "editor-grown", annotations: name == "editor-annotations"),
                      let frame = window.contentView?.superview else { continue }
                window.appearance = appearance
                frame.layoutSubtreeIfNeeded()
                frame.display()
                let url = directory.appendingPathComponent("\(name)-\(suffix).png")
                let bitmap = frame.bitmapImageRepForCachingDisplay(in: frame.bounds)
                bitmap.map { frame.cacheDisplay(in: frame.bounds, to: $0) }
                count(bitmap?.representation(using: .png, properties: [:]).map { (try? $0.write(to: url)) != nil } ?? false, url)
            }
            // Pins: the user's pixels, with an outline and a close button that do not change with the
            // appearance; drawn on both backdrops all the same.
            for (name, size, hovered) in [("pin", CGSize(width: 300, height: 180), false), ("pin-hovered", CGSize(width: 300, height: 180), true), ("pin-small", CGSize(width: 60, height: 40), true)] {
                guard let view = CaptureFixtures.pin(size: size, hovered: hovered) else { continue }
                let canvas = BackdropView(frame: NSRect(x: 0, y: 0, width: view.frame.width + 48, height: view.frame.height + 48))
                view.setFrameOrigin(NSPoint(x: 24, y: 24))
                canvas.addSubview(view)
                let url = directory.appendingPathComponent("\(name)-\(suffix).png")
                count(write(canvas, appearance: appearance, to: url), url)
            }
        }
        return expected
    }

    private static func settingsStates() -> [(String, AnyView)] {
        func general(_ login: LoginItem = LoginItem(), icon: Bool = true) -> AnyView {
            let store = SettingsStore(defaults: nil)
            store.showsMenuBarIcon = icon
            return page(.general, store, login: login)
        }
        func page(
            _ category: SettingsCategory, _ store: SettingsStore, _ recorder: ShortcutRecorder = ShortcutRecorder(),
            login: LoginItem = LoginItem(), browsers: BrowserAccess = BrowserAccess(), screenRecording: Permissions.ScreenRecording = .allowed
        ) -> AnyView {
            let navigation = SettingsNavigation()
            navigation.category = category
            // What the window has beside the sidebar and below the title bar.
            return AnyView(
                SettingsDetail(navigation: navigation, store: store, recorder: recorder, login: login, browsers: browsers, permissions: Permissions(screenRecording: screenRecording))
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
        func capture(
            _ recorder: ShortcutRecorder = ShortcutRecorder(), screenRecording: Permissions.ScreenRecording = .allowed,
            options: Bool = false, _ change: (inout CaptureSettings) -> Void = { _ in }
        ) -> AnyView {
            let store = SettingsStore(defaults: nil)
            change(&store.capture)
            return page(options ? .capture : .captureShortcuts, store, recorder, screenRecording: screenRecording)
        }
        func recorderWithTakenKeys() -> ShortcutRecorder {
            var system = ShortcutRecorder.System()
            system.shortcuts = { [KeyCombo(keyCode: 21, modifiers: [.command, .shift])] }
            return ShortcutRecorder(system: system)
        }
        func layout(_ change: (inout LayoutSettings) -> Void) -> AnyView {
            let store = SettingsStore(defaults: nil)
            change(&store.layout)
            return page(.layoutKeys, store)
        }
        func recorderWithHeldLayoutKeys() -> ShortcutRecorder {
            let recorder = ShortcutRecorder()
            recorder.layoutUnavailable = {
                [KeyCombo(keyCode: KeyCode.leftArrow, modifiers: [.control, .option]), KeyCombo(keyCode: KeyCode.rightArrow, modifiers: [.control, .option])]
            }
            return recorder
        }
        return [
            ("capture", capture()),
            ("capture-options", capture(options: true)),
            ("capture-saved", capture(options: true) { $0.destination = .save }),
            ("capture-both-options", capture(options: true) {
                $0.destination = .copyAndSave
                $0.folder = "/Applications"
            }),
            ("capture-both", capture {
                $0.destination = .copyAndSave
                $0.folder = "/Applications"
                $0.setShortcut(nil, for: .fullScreen)
                $0.setShortcut(KeyCombo(keyCode: 19, modifiers: [.command, .option]), for: .area)
            }),
            ("capture-recording", capture(ShortcutRecorder(recording: .captureArea, held: [.command, .shift]))),
            ("capture-refused", capture(ShortcutRecorder(
                recording: .captureArea,
                refusal: "macOS uses ⇧⌘4 itself. Switch it off in System Settings > Keyboard > Keyboard Shortcuts > Screenshots, or choose another."
            ))),
            ("capture-conflict", capture(recorderWithTakenKeys()) { $0.setShortcut(KeyCombo(keyCode: 21, modifiers: [.command, .shift]), for: .area) }),
            ("capture-no-permission", capture(screenRecording: .missing) { $0.destination = .copyAndSave }),
            ("capture-no-permission-options", capture(screenRecording: .missing, options: true) { $0.destination = .copyAndSave }),
            ("capture-restart", capture(screenRecording: .allowedAfterRestart)),
            ("capture-precise", capture(options: true) {
                $0.showsMagnifier = false
                $0.adjustsBeforeCapturing = true
            }),
            ("capture-previous", capture { $0.setShortcut(KeyCombo(keyCode: 21, modifiers: [.command, .shift, .option]), for: .previousArea) }),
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
            ("layout", page(.layoutKeys, SettingsStore(defaults: nil))),
            ("layout-changed", layout { $0.modifiers = [.control, .command] }),
            ("layout-off", layout { $0.modifiers = nil }),
            ("layout-recording", page(.layoutKeys, SettingsStore(defaults: nil), ShortcutRecorder(recording: .layout, held: [.control, .command]))),
            ("layout-refused", page(.layoutKeys, SettingsStore(defaults: nil), ShortcutRecorder(
                recording: .layout, refusal: "Use at least two of ⌃, ⌥ and ⌘. With one, arrow keys move the text cursor or switch desktops."
            ))),
            ("layout-held-elsewhere", page(.layoutKeys, SettingsStore(defaults: nil), recorderWithHeldLayoutKeys())),
            ("layout-no-permission", page(.layoutKeys, SettingsStore(defaults: nil), recorderWhileOff(needsPermission: true))),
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
            permissions: Permissions(screenRecording: .allowed), windows: AppWindows(setInDock: { _ in }), showPermissions: {}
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
            shortcut: SwitcherSettings.defaultShortcut, layoutModifiers: LayoutSettings.defaultModifiers, otherSwitcher: otherSwitcher,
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
