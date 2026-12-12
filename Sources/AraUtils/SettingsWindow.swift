import AppKit
import AraCore
import AraDesign
import AraPlatform
import SwiftUI
import SwitcherCore
import SwitcherPlatform
import UniformTypeIdentifiers

/// What the settings are sorted into: the app itself, then one category per utility.
enum SettingsCategory: Int, CaseIterable {
    case general, switcher

    var title: String {
        switch self {
        case .general: "General"
        case .switcher: "Window Switcher"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .switcher: "rectangle.on.rectangle"
        }
    }
}

/// The settings window, with a toolbar tab per category. Changes apply at once.
@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    let window: NSWindow
    private let tabs = SettingsTabs()
    private let recorder: ShortcutRecorder
    private let login: LoginItem
    private let browsers: BrowserAccess

    init(
        store: SettingsStore, recorder: ShortcutRecorder, login: LoginItem = LoginItem(), browsers: BrowserAccess,
        showPermissions: @escaping () -> Void
    ) {
        self.recorder = recorder
        self.login = login
        self.browsers = browsers
        for category in SettingsCategory.allCases {
            let page: NSViewController = switch category {
            case .general:
                Self.host(GeneralSettingsView(
                    store: store, login: login, showPermissions: showPermissions, quit: { NSApp.terminate(nil) }
                ))
            case .switcher:
                Self.host(SwitcherSettingsView(store: store, recorder: recorder, browsers: browsers))
            }
            page.title = category.title
            let item = NSTabViewItem(viewController: page)
            item.label = category.title
            item.image = NSImage(systemSymbolName: category.symbol, accessibilityDescription: nil)
            tabs.addTabViewItem(item)
        }
        window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        window.collectionBehavior = .moveToActiveSpace
        super.init()
        window.delegate = self
        tabs.fitWindow()
        window.center()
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
        host.sizingOptions = [.preferredContentSize]
        return host
    }

    /// Shows the window at this category, or where the user left it.
    func show(_ category: SettingsCategory? = nil) {
        login.refresh()
        recorder.clear()
        browsers.refresh()
        browsers.startWatching()
        if let category { select(category) }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        // Activation is only a request, which macOS may decline; the window must come forward anyway.
        window.orderFrontRegardless()
    }

    func select(_ category: SettingsCategory) { tabs.selectedTabViewItemIndex = category.rawValue }

    /// The login item and the shortcuts of macOS may have been changed in System Settings meanwhile.
    func windowDidBecomeKey(_ notification: Notification) {
        login.refresh()
        recorder.recheck()
        browsers.refresh()
    }
    func windowDidResignKey(_ notification: Notification) { recorder.focusLost() }
    func windowWillClose(_ notification: Notification) {
        recorder.cancel()
        browsers.stopWatching()
    }
    @objc private func appResigned() { recorder.focusLost() }
}

/// Toolbar tabs whose window takes the height of the page that is showing.
private final class SettingsTabs: NSTabViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        tabStyle = .toolbar
        transitionOptions = []
    }

    override func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        super.tabView(tabView, didSelect: tabViewItem)
        fitWindow()
    }

    override func preferredContentSizeDidChange(for viewController: NSViewController) {
        super.preferredContentSizeDidChange(for: viewController)
        fitWindow()
    }

    /// Keeps the top edge, with the tabs, where it is.
    func fitWindow() {
        guard tabViewItems.indices.contains(selectedTabViewItemIndex),
              let page = tabViewItems[selectedTabViewItemIndex].viewController, let window = view.window
        else { return }
        let size = page.preferredContentSize
        guard size.width > 0, size.height > 0 else { return }
        var frame = window.frameRect(forContentRect: NSRect(origin: .zero, size: size))
        frame.origin = NSPoint(x: window.frame.minX, y: window.frame.maxY - frame.height)
        if frame != window.frame { window.setFrame(frame, display: true) }
    }
}

/// A page of settings: a grouped form, which scrolls only if the display is too low for it, and
/// an optional footer that always stays in view.
private struct SettingsPage<Content: View, Footer: View>: View {
    let maximumHeight: CGFloat
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer
    @State private var formHeight: CGFloat = 0
    @State private var footerHeight: CGFloat = 0

    private var available: CGFloat { maximumHeight - footerHeight }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                Form { content }
                    .formStyle(.grouped)
                    .scrollDisabled(true)
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGFloat.self, of: \.size.height) { formHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: formHeight == 0 ? nil : min(formHeight, available))
            if formHeight > available { Divider() }
            footer.onGeometryChange(for: CGFloat.self, of: \.size.height) { footerHeight = $0 }
        }
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// The tallest a page may get: the display without the menu bar, the Dock and the window's toolbar.
@MainActor
private var tallestPage: CGFloat { (NSScreen.main?.visibleFrame.height ?? 800) - 100 }

// MARK: General

/// What concerns AraUtils as a whole, whichever utilities are in use.
struct GeneralSettingsView: View {
    @ObservedObject var store: SettingsStore
    @ObservedObject var login: LoginItem
    let showPermissions: () -> Void
    let quit: () -> Void

    var body: some View {
        SettingsPage(maximumHeight: tallestPage) {
            Section {
                loginRow
                Toggle(isOn: $store.showsMenuBarIcon) {
                    Text("Show icon in the menu bar")
                    if !store.showsMenuBarIcon {
                        Text("To get back here, open AraUtils again. The icon still appears if switching stops working.")
                    }
                }
            }
        } footer: {
            HStack {
                Button("Permissions…", action: showPermissions)
                Spacer()
                Button("Quit AraUtils", action: quit)
            }
            .padding([.horizontal, .bottom], Tokens.Space.xl)
        }
    }

    private var loginRow: some View {
        Toggle(isOn: Binding(get: { login.state != .off }, set: { login.set($0) })) {
            Text("Start at login")
            if let problem = login.problem {
                Text(problem).foregroundStyle(.red)
            } else if login.state == .needsApproval {
                Text("Not active yet. Allow AraUtils under Login Items in System Settings.")
                Button("Open Login Items…", action: login.openSystemSettings)
                    .controlSize(.small)
            }
        }
    }
}

// MARK: Window Switcher

struct SwitcherSettingsView: View {
    @ObservedObject var store: SettingsStore
    @ObservedObject var recorder: ShortcutRecorder
    @ObservedObject var browsers: BrowserAccess
    var maximumHeight = tallestPage

    var body: some View {
        SettingsPage(maximumHeight: maximumHeight) {
            if let reason = recorder.offReason() {
                Section {
                    Label {
                        Text("Window switching is off")
                        Text(reason)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    }
                }
            }
            Section("Shortcuts") {
                ForEach(SwitcherScope.allCases, id: \.self) { ShortcutRow(scope: $0, store: store, recorder: recorder) }
            }
            Section("Windows to Show") {
                Toggle("Minimized windows", isOn: $store.switcher.filter.showsMinimized)
                Toggle("Windows of hidden apps", isOn: $store.switcher.filter.showsHiddenApps)
                Toggle(isOn: $store.switcher.filter.showsOtherDesktops) {
                    Text("Windows on other desktops")
                    Text("Includes full-screen windows.")
                }
            }
            Section("Search") { BrowserTabRows(isOn: $store.switcher.findsTabs, browsers: browsers) }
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
            Section("Exceptions") { ExceptionRows(exceptions: $store.switcher.exceptions) }
        } footer: {
            EmptyView()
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
                        Button("Allow…") { browsers.allow([entry.bundleID]) }
                            .disabled(browsers.isAsking)
                            .accessibilityLabel("Allow finding tabs in \(entry.name)")
                    case .refused:
                        Button("Open Settings…") { browsers.openSystemSettings() }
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

/// What a shortcut is for, how to use it, and the field that records it.
private struct ShortcutRow: View {
    let scope: SwitcherScope
    @ObservedObject var store: SettingsStore
    @ObservedObject var recorder: ShortcutRecorder

    private var shortcut: KeyCombo? { store.switcher.shortcuts[scope] }
    private var isRecording: Bool { recorder.recording == scope }
    private var isPlaceholder: Bool { isRecording ? recorder.held.isEmpty : shortcut == nil }

    var body: some View {
        LabeledContent {
            HStack(spacing: Tokens.Space.sm) {
                if !recorder.isRecording { resetButton }
                field
            }
        } label: {
            Text(scope.title)
            if let refusal = recorder.refusal, recorder.refusedScope == scope {
                Text(refusal).foregroundStyle(.red)
            } else if isRecording {
                Text("Press Escape to cancel.")
            } else {
                Text(explanation)
                if let shortcut, let warning = recorder.warning(about: shortcut, for: scope) {
                    Text(warning).foregroundStyle(.orange)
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
        Button { recorder.choose(new, for: scope) } label: { Image(systemName: symbol) }
            .buttonStyle(.borderless)
            .help(help)
            .accessibilityLabel(spoken)
    }

    private var field: some View {
        Button { recorder.start(scope) } label: {
            Text(fieldText)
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
        .accessibilityLabel(isRecording ? "Press a shortcut" : "Shortcut for \(scope.phrase), \(shortcut?.spoken ?? "none")")
        .accessibilityHint("Records another shortcut")
    }

    private var fieldText: String {
        guard isRecording else { return shortcut?.display ?? "Add Shortcut" }
        return recorder.held.isEmpty ? "Press a shortcut" : recorder.held.symbols + "…"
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
