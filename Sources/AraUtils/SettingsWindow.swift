import AppKit
import AraCore
import AraDesign
import AraPlatform
import CaptureCore
import CapturePlatform
import Combine
import LayoutCore
import SwiftUI
import SwitcherCore
import SwitcherPlatform
import UniformTypeIdentifiers

/// The pages of the settings: the app itself, then those of each utility.
enum SettingsCategory: String, CaseIterable {
    case general, shortcuts, windows, search, exceptions, layoutKeys, captureShortcuts, capture

    /// The utility a page belongs to; nil for the app itself.
    var utility: String? {
        switch self {
        case .general: nil
        case .shortcuts, .windows, .search, .exceptions: Self.switcher
        case .layoutKeys: "Window Layout"
        case .captureShortcuts, .capture: "Screenshots"
        }
    }
    static let switcher = "Window Switcher"

    var title: String {
        switch self {
        case .general: "General"
        case .shortcuts: "Shortcuts"
        case .windows: "Windows"
        case .search: "Search"
        case .exceptions: "Exceptions"
        case .layoutKeys: "Keyboard"
        case .captureShortcuts: "Shortcuts"
        case .capture: "Capture"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .shortcuts: "keyboard"
        case .windows: "rectangle.on.rectangle"
        case .search: "magnifyingglass"
        case .exceptions: "nosign.app"
        case .layoutKeys: "rectangle.split.2x1"
        case .captureShortcuts: "keyboard"
        case .capture: "camera.viewfinder"
        }
    }
}

@MainActor
final class SettingsNavigation: ObservableObject {
    @Published var category = SettingsCategory.general
}

/// The settings window: a sidebar and the page chosen in it. Changes apply at once.
@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    static let size = NSSize(width: 680, height: 480)
    static let sidebarWidth: CGFloat = 180

    let window: NSWindow
    private let navigation = SettingsNavigation()
    private let recorder: ShortcutRecorder
    private let login: LoginItem
    private let browsers: BrowserAccess
    private let windows: AppWindows
    /// One for each thing that can be allowed, as the user may be after several.
    private var trips: [String: ReturnTrip] = [:]
    private var titles: AnyCancellable?

    init(
        store: SettingsStore, recorder: ShortcutRecorder, login: LoginItem = LoginItem(), browsers: BrowserAccess,
        permissions: Permissions, windows: AppWindows, showPermissions: @escaping () -> Void
    ) {
        self.recorder = recorder
        self.login = login
        self.browsers = browsers
        self.windows = windows
        window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.size), styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered, defer: true
        )
        super.init()

        let split = NSSplitViewController()
        let sidebar = NSSplitViewItem(sidebarWithViewController: Self.host(SettingsSidebar(navigation: navigation)))
        sidebar.canCollapse = false
        sidebar.minimumThickness = Self.sidebarWidth
        sidebar.maximumThickness = Self.sidebarWidth
        split.addSplitViewItem(sidebar)
        split.addSplitViewItem(NSSplitViewItem(viewController: Self.host(SettingsDetail(
            navigation: navigation, store: store, recorder: recorder, login: login, browsers: browsers, permissions: permissions,
            actions: SettingsActions(
                showPermissions: showPermissions, quit: { NSApp.terminate(nil) },
                allowBrowser: { [weak self] in self?.allowBrowser($0) },
                openAutomation: { [weak self] in self?.openAutomation(for: $0) },
                openLoginItems: { [weak self] in self?.openLoginItems() }
            )
        ))))
        window.contentViewController = split
        window.setContentSize(Self.size)
        // An empty toolbar gives the title its place beside the sidebar.
        window.toolbar = NSToolbar()
        window.toolbarStyle = .unified
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenNone]
        window.delegate = self
        window.center()
        titles = navigation.$category.sink { [window, recorder] category in
            // Its field goes with the page.
            if recorder.isRecording { recorder.cancel() }
            window.title = category.title
            window.subtitle = category.utility ?? ""
        }
        recorder.bringToFront = { [weak window] in
            guard let window else { return false }
            if !NSApp.isActive || !window.isKeyWindow {
                NSApp.activate()
                window.makeKeyAndOrderFront(nil)
            }
            return NSApp.isActive && window.isKeyWindow
        }
        NotificationCenter.default.addObserver(
            self, selector: #selector(appResigned), name: NSApplication.didResignActiveNotification, object: nil
        )
    }

    private static func host(_ view: some View) -> NSViewController {
        let host = NSHostingController(rootView: view)
        // The window decides on the size, not the page.
        host.sizingOptions = []
        return host
    }

    /// Shows the window at this page, or where the user left it.
    func show(_ category: SettingsCategory? = nil) {
        login.refresh()
        recorder.clear()
        browsers.refresh()
        browsers.startWatching()
        if let category { select(category) }
        windows.show(window, as: "Settings")
    }

    func select(_ category: SettingsCategory) { navigation.category = category }

    // MARK: Permissions on the way

    private func comeBack() {
        guard windows.contains(window) else { return }
        windows.show(window)
    }

    private func trip(for target: String) -> ReturnTrip {
        let trip = trips[target] ?? ReturnTrip()
        trips[target] = trip
        return trip
    }

    private func allowBrowser(_ bundleID: String) {
        browsers.allow([bundleID]) { [weak self] in self?.comeBack() }
    }

    private func openAutomation(for bundleID: String) {
        browsers.openSystemSettings()
        trip(for: bundleID).wait(
            look: { [browsers] in browsers.refresh() },
            until: { [browsers] in browsers.entries.first { $0.bundleID == bundleID }?.permission == .allowed },
            then: { [weak self] in self?.comeBack() }
        )
    }

    private func openLoginItems() {
        login.openSystemSettings()
        trip(for: "login").wait(
            look: { [login] in login.refresh() }, until: { [login] in login.state == .on },
            then: { [weak self] in self?.comeBack() }
        )
    }

    /// The login item and the shortcuts of macOS may have been changed in System Settings meanwhile.
    func windowDidBecomeKey(_ notification: Notification) {
        login.refresh()
        recorder.recheck()
        browsers.refresh()
    }
    func windowDidResignKey(_ notification: Notification) { recorder.focusLost() }
    func windowWillClose(_ notification: Notification) {
        trips.values.forEach { $0.cancel() }
        recorder.cancel()
        browsers.stopWatching()
    }
    @objc private func appResigned() { recorder.focusLost() }
}

/// What the pages can start that happens elsewhere.
struct SettingsActions {
    var showPermissions: () -> Void = {}
    var quit: () -> Void = {}
    var allowBrowser: (String) -> Void = { _ in }
    var openAutomation: (String) -> Void = { _ in }
    var openLoginItems: () -> Void = {}
}

struct SettingsSidebar: View {
    @ObservedObject var navigation: SettingsNavigation

    private static let utilities = SettingsCategory.allCases.compactMap(\.utility).reduce(into: [String]()) { names, name in
        if !names.contains(name) { names.append(name) }
    }

    var body: some View {
        // A list offers to select nothing; there is always a page.
        List(selection: Binding(get: { navigation.category }, set: { if let category = $0 { navigation.category = category } })) {
            rows(of: nil)
            ForEach(Self.utilities, id: \.self) { utility in
                Section(utility) { rows(of: utility) }
            }
        }
        .listStyle(.sidebar)
    }

    private func rows(of utility: String?) -> some View {
        ForEach(SettingsCategory.allCases.filter { $0.utility == utility }, id: \.self) { category in
            Label(category.title, systemImage: category.symbol).tag(Optional(category))
        }
    }
}

/// The page chosen in the sidebar. It scrolls only if it has more than fits.
struct SettingsDetail: View {
    @ObservedObject var navigation: SettingsNavigation
    @ObservedObject var store: SettingsStore
    @ObservedObject var recorder: ShortcutRecorder
    @ObservedObject var login: LoginItem
    @ObservedObject var browsers: BrowserAccess
    @ObservedObject var permissions: Permissions
    var actions = SettingsActions()

    var body: some View {
        Form {
            if navigation.category.utility == SettingsCategory.switcher, let reason = recorder.offReason() { offNotice(reason) }
            switch navigation.category {
            case .general: GeneralPage(store: store, login: login, needsPermission: recorder.needsPermission(), actions: actions)
            case .shortcuts:
                Section {
                    ForEach(SwitcherScope.allCases, id: \.self) { ShortcutRow(scope: $0, store: store, recorder: recorder) }
                }
            case .windows: WindowsPage(store: store)
            case .search: Section { BrowserTabRows(isOn: $store.switcher.findsTabs, browsers: browsers, actions: actions) }
            case .exceptions: Section { ExceptionRows(exceptions: $store.switcher.exceptions) }
            case .layoutKeys: LayoutPage(store: store, recorder: recorder, showPermissions: actions.showPermissions)
            case .captureShortcuts, .capture:
                CapturePage(
                    part: navigation.category == .capture ? .options : .shortcuts, store: store, recorder: recorder,
                    screenRecording: permissions.screenRecording, showPermissions: actions.showPermissions
                )
            }
        }
        .formStyle(.grouped)
        .scrollBounceBehavior(.basedOnSize)
        // Each page starts at its top.
        .id(navigation.category)
    }

    private func offNotice(_ reason: String) -> some View {
        Section {
            Label {
                LabeledContent {
                    if recorder.needsPermission() { Button("Permissions…", action: actions.showPermissions) }
                } label: {
                    Text("Window switching is off")
                    Text(reason)
                }
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            }
        }
    }
}

/// What concerns AraUtils as a whole, whichever utilities are in use.
private struct GeneralPage: View {
    @ObservedObject var store: SettingsStore
    @ObservedObject var login: LoginItem
    let needsPermission: Bool
    let actions: SettingsActions

    var body: some View {
        Section {
            loginRow
            Toggle(isOn: $store.showsMenuBarIcon) {
                Text("Show icon in the menu bar")
                if !store.showsMenuBarIcon {
                    Text("To get back here, open AraUtils again. The icon still appears if switching stops working.")
                }
            }
        }
        Section {
            LabeledContent {
                Button("Show…", action: actions.showPermissions).accessibilityLabel("Show permissions")
            } label: {
                Text("Permissions")
                if needsPermission {
                    Text.problem("Accessibility is not allowed, so window switching is off.", .orange)
                } else {
                    Text("Accessibility and Screen Recording.")
                }
            }
        }
        Section {
            LabeledContent {
                Button("Quit AraUtils", action: actions.quit)
            } label: {
                Text("AraUtils keeps running when you close this window.").font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private var loginRow: some View {
        Toggle(isOn: Binding(get: { login.state != .off }, set: { login.set($0) })) {
            Text("Start at login")
            if let problem = login.problem {
                Text.problem(problem, .red)
            } else if login.state == .needsApproval {
                Text("Not active yet. Allow AraUtils under Login Items in System Settings.")
                Button("Open Login Items…", action: actions.openLoginItems)
                    .controlSize(.small)
            }
        }
    }
}

private extension Text {
    /// A line about something wrong. Only its symbol has the colour, which is too faint for text.
    static func problem(_ text: String, _ color: Color) -> Text {
        let symbol = Text(Image(systemName: "exclamationmark.triangle.fill")).foregroundStyle(color)
        return Text("\(symbol) \(Text(text))").foregroundStyle(.primary)
    }
}

/// Which windows the switcher shows, and how.
private struct WindowsPage: View {
    @ObservedObject var store: SettingsStore

    var body: some View {
        Section("Windows to Show") {
            Toggle("Minimized windows", isOn: $store.switcher.filter.showsMinimized)
            Toggle("Windows of hidden apps", isOn: $store.switcher.filter.showsHiddenApps)
            Toggle(isOn: $store.switcher.filter.showsOtherDesktops) {
                Text("Windows on other desktops")
                Text("Includes full-screen windows.")
            }
            Toggle(isOn: $store.switcher.filter.showsAppsWithoutWindows) {
                Text("Apps without windows")
                Text("At the end of the list. A search finds them either way.")
            }
        }
        Section("Appearance") {
            Picker("Size", selection: $store.switcher.size) {
                Text("Small").tag(SwitcherSettings.Size.small)
                Text("Medium").tag(SwitcherSettings.Size.medium)
                Text("Large").tag(SwitcherSettings.Size.large)
            }
            .pickerStyle(.segmented)
            Picker(selection: $store.switcher.showDelay) {
                ForEach(SwitcherSettings.showDelays, id: \.self) { Text(Self.title(forDelay: $0)).tag($0) }
            } label: {
                Text("Show windows after")
                if store.switcher.showDelay > 0 { Text("A quick tap switches without showing them.") }
            }
        }
    }

    private static func title(forDelay delay: TimeInterval) -> String {
        delay == 0 ? "No delay" : "\(delay.formatted(.number.precision(.fractionLength(1)))) seconds"
    }
}

/// Whether a search finds browser tabs, and which browsers may be asked for them.
private struct BrowserTabRows: View {
    @Binding var isOn: Bool
    @ObservedObject var browsers: BrowserAccess
    let actions: SettingsActions

    var body: some View {
        Toggle(isOn: $isOn) {
            Text("Find browser tabs")
            Text("By title and address, also in private windows. AraUtils does not save or send them.")
        }
        if isOn {
            ForEach(browsers.entries) { entry in
                LabeledContent {
                    switch entry.permission {
                    case .allowed:
                        Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green).labelStyle(StatusLabelStyle())
                    case .undecided:
                        Button("Allow…") { actions.allowBrowser(entry.bundleID) }
                            .disabled(browsers.isAsking)
                            .accessibilityLabel("Allow finding tabs in \(entry.name)")
                    case .refused:
                        Button("Open Settings…") { actions.openAutomation(entry.bundleID) }
                    case .notRunning:
                        Text("Not open").foregroundStyle(.secondary)
                    }
                } label: {
                    HStack(spacing: Tokens.Space.sm) {
                        Image(nsImage: AppIcon.image(of: entry.bundleID)).resizable().frame(width: 20, height: 20).accessibilityHidden(true)
                        VStack(alignment: .leading) {
                            Text(entry.name)
                            switch entry.permission {
                            case .refused:
                                Text("Refused in System Settings, under Automation.").font(.callout).foregroundStyle(.secondary)
                            case .notRunning:
                                Text("Open it to see or change its access.").font(.callout).foregroundStyle(.secondary)
                            case .allowed, .undecided:
                                EmptyView()
                            }
                        }
                    }
                }
            }
            if browsers.entries.isEmpty {
                Text("None of your browsers shares its tabs. Safari, Chrome, Brave, Edge, Vivaldi and Opera do.").foregroundStyle(.secondary)
            }
        }
    }

    /// A coloured symbol beside a plain word, as in the setup window.
    private struct StatusLabelStyle: LabelStyle {
        func makeBody(configuration: Configuration) -> some View {
            HStack(spacing: Tokens.Space.xs) {
                configuration.icon
                configuration.title.foregroundStyle(Color.secondary)
            }
        }
    }
}

@MainActor
private enum AppIcon {
    static func image(of bundleID: String) -> NSImage {
        // Safari is reached through a link, whose icon has an arrow.
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID).map { NSWorkspace.shared.icon(forFile: $0.resolvingSymlinksInPath().path) }
            ?? NSWorkspace.shared.icon(for: .applicationBundle)
    }
}

private struct ShortcutFieldButton: View {
    let symbol: String
    let help: String
    let spoken: String
    let action: () -> Void

    var body: some View {
        Button(action: action) { Image(systemName: symbol) }
            .buttonStyle(.borderless)
            .help(help)
            .accessibilityLabel(spoken)
    }
}

/// Shows a shortcut and records another one when clicked.
private struct ShortcutField: View {
    let purpose: ShortcutPurpose
    let shortcut: KeyCombo?
    @ObservedObject var recorder: ShortcutRecorder

    private var isRecording: Bool { recorder.recording == purpose }
    private var isPlaceholder: Bool { isRecording ? recorder.held.isEmpty : shortcut == nil }

    var body: some View {
        Button { recorder.start(purpose) } label: {
            Text(purpose == .layout ? layoutText : text)
                .font(.system(size: 13, weight: isPlaceholder ? .regular : .medium))
                .foregroundStyle(isPlaceholder ? .secondary : .primary)
                .frame(minWidth: 120)
                .padding(.vertical, Tokens.Space.xs)
                .padding(.horizontal, Tokens.Space.sm)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(isRecording ? Color.accentColor : Color(nsColor: .separatorColor), lineWidth: isRecording ? 2 : 1)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            isRecording ? (purpose == .layout ? "Hold the keys and press an arrow key" : "Press a shortcut")
                : purpose == .layout ? "Keys for arranging windows, \(shortcut.map { $0.modifiers.spoken + " and the arrow keys" } ?? "none")"
                : "Shortcut for \(purpose.phrase), \(shortcut?.spoken ?? "none")"
        )
        .accessibilityHint("Records another shortcut")
    }

    private var layoutText: String {
        guard isRecording else { return shortcut?.modifiers.arrowsDisplay ?? "Add Keys" }
        return recorder.held.isEmpty ? "Hold keys, press an arrow" : recorder.held.symbols + " Arrows…"
    }

    private var text: String {
        guard isRecording else { return shortcut?.display ?? "Add Shortcut" }
        return recorder.held.isEmpty ? "Press a shortcut" : recorder.held.symbols + "…"
    }
}

/// The keys that arrange windows, and what each arrow does.
private struct LayoutPage: View {
    @ObservedObject var store: SettingsStore
    @ObservedObject var recorder: ShortcutRecorder
    let showPermissions: () -> Void

    private var modifiers: Modifiers? { store.layout.modifiers }
    private var isRecording: Bool { recorder.recording == .layout }

    var body: some View {
        Section {
            LabeledContent {
                HStack(spacing: Tokens.Space.sm) {
                    if !recorder.isRecording { buttons }
                    ShortcutField(purpose: .layout, shortcut: modifiers.map(LayoutSettings.combo(for:)), recorder: recorder)
                }
            } label: {
                Text("Arrange the window in front")
                if let refusal = recorder.refusal, recorder.refusedScope == .layout {
                    Text.problem(refusal, .red)
                } else if isRecording {
                    Text("Hold the keys and press an arrow key. Escape cancels.")
                } else if recorder.needsPermission() {
                    Text.problem("Works once AraUtils may use Accessibility.", .orange)
                    Button("Allow…", action: showPermissions).controlSize(.small)
                } else if recorder.offReason() != nil {
                    Text.problem("Works once window switching is on.", .orange)
                } else {
                    Text("Hold these keys and press an arrow key.")
                    if let warning { Text.problem(warning, .orange) }
                }
            }
        }
        if let modifiers {
            Section {
                legend("Left or right half, then on to the next screen", modifiers.symbols + " ←  →", "\(modifiers.spoken) Left Arrow, Right Arrow")
                legend("Fill the screen, or the top quarter of a half", modifiers.symbols + " ↑", "\(modifiers.spoken) Up Arrow")
                legend("Back to before, minimize, or the bottom quarter", modifiers.symbols + " ↓", "\(modifiers.spoken) Down Arrow")
                legend("To the screen in that direction", modifiers.union(.shift).arrowsDisplay, "\(modifiers.union(.shift).spoken) and an arrow key")
                Text("In the switcher, the same keys arrange the selected window.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } else {
            Section {
                Text("Arranging windows with the keyboard is off.").foregroundStyle(.secondary)
            }
        }
        Section("Dragging") {
            Toggle(isOn: $store.layout.dropZones) {
                Text("Show drop zones when ⇧ is held while dragging a window")
                Text("Let go over a zone to arrange the window: a corner for a quarter, a side for a half, the top to fill the screen.")
            }
        }
    }

    private var warning: String? {
        let held = recorder.layoutUnavailable()
        guard !held.isEmpty else { return nil }
        let list = held.map(\.display).formatted(.list(type: .and).locale(Locale(identifier: "en_US")))
        return "Another app already uses \(list). Quit it or choose other keys."
    }

    private func legend(_ label: String, _ keys: String, _ spoken: String) -> some View {
        LabeledContent {
            Text(keys).foregroundStyle(.secondary).accessibilityLabel(spoken)
        } label: {
            Text(label)
        }
    }

    @ViewBuilder private var buttons: some View {
        let standard = LayoutSettings.defaultModifiers
        if modifiers != standard {
            ShortcutFieldButton(
                symbol: "arrow.counterclockwise", help: "Use \(standard.arrowsDisplay) again", spoken: "Use \(standard.spoken) and the arrow keys again"
            ) { recorder.choose(LayoutSettings.combo(for: standard), for: .layout) }
        }
        if modifiers != nil {
            ShortcutFieldButton(symbol: "xmark.circle.fill", help: "Turn off arranging with the keyboard", spoken: "Turn off arranging with the keyboard") {
                recorder.choose(nil, for: .layout)
            }
        }
    }
}

/// Everything about capturing the screen.
/// The two pages of the screenshots: their shortcuts, and how capturing works.
private struct CapturePage: View {
    enum Part { case shortcuts, options }

    let part: Part
    @ObservedObject var store: SettingsStore
    @ObservedObject var recorder: ShortcutRecorder
    let screenRecording: Permissions.ScreenRecording
    let showPermissions: () -> Void

    var body: some View {
        if screenRecording != .allowed {
            Section {
                Label {
                    LabeledContent {
                        Button("Permissions…", action: showPermissions)
                    } label: {
                        Text(screenRecording == .missing
                            ? "Screenshots are off until Screen Recording is allowed." : "Screenshots are off until AraUtils is restarted.")
                    }
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
            }
        }
        if part == .shortcuts {
            Section {
                ForEach(CaptureKind.allCases, id: \.self) { CaptureShortcutRow(kind: $0, store: store, recorder: recorder) }
            }
        } else {
            options
        }
    }

    @ViewBuilder private var options: some View {
        Section("Selecting") {
            Toggle(isOn: $store.capture.showsMagnifier) {
                Text("Magnifier")
                Text("The pixels under the pointer, enlarged.")
            }
            Toggle(isOn: $store.capture.adjustsBeforeCapturing) {
                Text("Adjust before capturing")
                Text("After you let go, move the edges and press Return to capture.")
            }
        }
        Section("After Capturing") {
            Picker("Captures are", selection: $store.capture.destination) {
                Text("Copied").tag(CaptureDestination.copy)
                Text("Saved").tag(CaptureDestination.save)
                Text("Copied and saved").tag(CaptureDestination.copyAndSave)
            }
            if store.capture.destination.saves {
                LabeledContent {
                    Button("Choose…", action: chooseFolder).accessibilityLabel("Choose another folder")
                } label: {
                    Text("Folder")
                    Text(CaptureStore().name(of: store.capture.folder)).help(store.capture.folder ?? CaptureStore.standardFolder.path)
                }
            }
        }
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "Choose"
        panel.directoryURL = store.capture.folder.map { URL(fileURLWithPath: $0) } ?? CaptureStore.standardFolder.deletingLastPathComponent()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        // Choosing the default one is going back to it, so that it is created again if it goes.
        let isStandard = url.standardizedFileURL.path == CaptureStore.standardFolder.standardizedFileURL.path
        store.capture.folder = isStandard ? nil : url.path
    }
}

private struct CaptureShortcutRow: View {
    let kind: CaptureKind
    @ObservedObject var store: SettingsStore
    @ObservedObject var recorder: ShortcutRecorder

    private var purpose: ShortcutPurpose { ShortcutPurpose(kind) }
    private var shortcut: KeyCombo? { store.capture.shortcuts[kind] }

    var body: some View {
        LabeledContent {
            HStack(spacing: Tokens.Space.sm) {
                if !recorder.isRecording { buttons }
                ShortcutField(purpose: purpose, shortcut: shortcut, recorder: recorder)
            }
        } label: {
            Text(kind.title)
            if let refusal = recorder.refusal, recorder.refusedScope == purpose {
                Text.problem(refusal, .red)
            } else if recorder.recording == purpose {
                Text("Press Escape to cancel.")
            } else {
                Text(kind.explanation)
                if let shortcut, let warning = recorder.warning(about: shortcut, for: purpose) { Text.problem(warning, .orange) }
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        if let standard = CaptureSettings.defaultShortcuts[kind], shortcut != standard {
            ShortcutFieldButton(symbol: "arrow.counterclockwise", help: "Use \(standard.display) again", spoken: "Use \(standard.spoken) again") {
                recorder.choose(standard, for: purpose)
            }
        }
        if shortcut != nil {
            ShortcutFieldButton(symbol: "xmark.circle.fill", help: "Remove this shortcut", spoken: "Remove the shortcut for \(purpose.phrase)") {
                recorder.choose(nil, for: purpose)
            }
        }
    }
}

/// What a shortcut is for, how to use it, and the field that records it.
private struct ShortcutRow: View {
    let scope: SwitcherScope
    @ObservedObject var store: SettingsStore
    @ObservedObject var recorder: ShortcutRecorder

    private var shortcut: KeyCombo? { store.switcher.shortcuts[scope] }
    private var purpose: ShortcutPurpose { ShortcutPurpose(scope) }
    private var isRecording: Bool { recorder.recording == purpose }

    var body: some View {
        LabeledContent {
            HStack(spacing: Tokens.Space.sm) {
                if !recorder.isRecording { resetButton }
                ShortcutField(purpose: purpose, shortcut: shortcut, recorder: recorder)
            }
        } label: {
            Text(scope.title)
            if let refusal = recorder.refusal, recorder.refusedScope == purpose {
                Text.problem(refusal, .red)
            } else if isRecording {
                Text("Press Escape to cancel.")
            } else {
                Text(explanation)
                if let shortcut, let warning = recorder.warning(about: shortcut, for: purpose) {
                    Text.problem(warning, .orange)
                }
            }
        }
    }

    @ViewBuilder private var resetButton: some View {
        if scope == .allWindows {
            let standard = SwitcherSettings.defaultShortcut
            if shortcut != standard {
                button("arrow.counterclockwise", help: "Use \(standard.display) again", spoken: "Use \(standard.spoken) again", standard)
            }
        } else if shortcut != nil {
            button("xmark.circle.fill", help: "Remove this shortcut", spoken: "Remove the shortcut for \(scope.phrase)", nil)
        }
    }

    private func button(_ symbol: String, help: String, spoken: String, _ new: KeyCombo?) -> some View {
        ShortcutFieldButton(symbol: symbol, help: help, spoken: spoken) { recorder.choose(new, for: purpose) }
    }

    private var explanation: String {
        guard let shortcut else {
            return switch scope {
            case .allWindows, .activeApp: "For example ⌥\(KeyNames.symbol(Self.keyAboveTab))."
            case .screen: "The screen you are working on, if you have several."
            }
        }
        let hold = shortcut.modifiers.symbols
        let usage = scope == .allWindows ? "Hold \(hold) and press \(KeyNames.symbol(shortcut.keyCode)). Release \(hold) to switch. " : ""
        // Nothing is taken from anyone while switching is off.
        guard recorder.offReason() == nil else { return usage }
        if let replaced = recorder.replacement(by: shortcut) {
            return usage + "Replaces \(replaced) while AraUtils is running."
        }
        return shortcut == SwitcherSettings.defaultShortcut ? usage : usage + "Other apps no longer receive \(shortcut.display)."
    }

    /// The key macOS itself uses to go to the next window of an app, which depends on the keyboard.
    private static var keyAboveTab: UInt32 {
        SystemShortcuts.replaceable.keys.first { $0.keyCode != KeyCode.tab }?.keyCode ?? 50
    }
}

/// The apps that are treated differently, and the menu that adds one.
private struct ExceptionRows: View {
    @Binding var exceptions: [AppException]

    var body: some View {
        // First, so that a long list does not push it out of sight.
        LabeledContent {
            Menu("Add App…") {
                ForEach(candidates) { app in Button(app.name) { add(app) } }
                Divider()
                Button("Other…", action: chooseOther)
            }
            .fixedSize()
        } label: {
            Text("For apps you never switch to, or that need the shortcuts themselves.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        ForEach($exceptions) { $exception in
            LabeledContent {
                Picker("Treatment of \(exception.name)", selection: $exception.treatment) {
                    Text("Leave out its windows").tag(AppException.Treatment.hidesWindows)
                    Text("Turn shortcuts off in it").tag(AppException.Treatment.turnsShortcutsOff)
                }
                .labelsHidden()
                .fixedSize()
                Button { remove(exception) } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.borderless)
                    .help("Remove this exception")
                    .accessibilityLabel("Remove the exception for \(exception.name)")
            } label: {
                HStack(spacing: Tokens.Space.sm) {
                    Image(nsImage: AppIcon.image(of: exception.bundleID)).resizable().frame(width: 20, height: 20).accessibilityHidden(true)
                    Text(exception.name).lineLimit(1).truncationMode(.middle)
                }
            }
        }
    }

    /// Running apps with windows of their own that are not in the list yet.
    private var candidates: [AppException] {
        var seen = Set(exceptions.map(\.bundleID) + [Bundle.main.bundleIdentifier ?? ""])
        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { app in app.bundleIdentifier.map { AppException(bundleID: $0, name: app.localizedName ?? $0) } }
            .filter { seen.insert($0.bundleID).inserted }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func add(_ app: AppException) {
        guard !exceptions.contains(where: { $0.bundleID == app.bundleID }) else { return }
        exceptions.append(app)
    }

    private func remove(_ app: AppException) { exceptions.removeAll { $0.bundleID == app.bundleID } }

    private func chooseOther() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.applicationBundle]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "Add"
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            guard let id = Bundle(url: url)?.bundleIdentifier else { continue }
            add(AppException(bundleID: id, name: FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")))
        }
    }
}

private extension CaptureKind {
    var title: String {
        switch self {
        case .area: "Capture area"
        case .fullScreen: "Capture full screen"
        case .previousArea: "Capture previous area"
        case .text: "Capture text"
        }
    }

    var explanation: String {
        switch self {
        case .area: "Drag over an area, or press Space and click a window."
        case .fullScreen: "The screen the pointer is on."
        case .previousArea: "The same area as last time, at once."
        case .text: "Select an area to copy the text in it, or what a QR code says."
        }
    }
}
