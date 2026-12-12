import AppKit
import AraCore
import AraDesign
import AraPlatform
import SwiftUI
import SwitcherCore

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

    init(
        store: SettingsStore, recorder: ShortcutRecorder, login: LoginItem = LoginItem(),
        showPermissions: @escaping () -> Void
    ) {
        self.recorder = recorder
        self.login = login
        for category in SettingsCategory.allCases {
            let page: NSViewController = switch category {
            case .general:
                Self.host(GeneralSettingsView(
                    store: store, login: login, showPermissions: showPermissions, quit: { NSApp.terminate(nil) }
                ))
            case .switcher:
                Self.host(SwitcherSettingsView(store: store, recorder: recorder))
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
    }
    func windowDidResignKey(_ notification: Notification) { recorder.focusLost() }
    func windowWillClose(_ notification: Notification) { recorder.cancel() }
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
    var maximumHeight = tallestPage

    private var shortcut: KeyCombo { store.switcher.shortcut }

    var body: some View {
        SettingsPage(maximumHeight: maximumHeight) {
            Section("Shortcut") { shortcutRow }
            Section("Windows to Show") {
                Toggle("Minimized windows", isOn: $store.switcher.filter.showsMinimized)
                Toggle("Windows of hidden apps", isOn: $store.switcher.filter.showsHiddenApps)
                Toggle(isOn: $store.switcher.filter.showsOtherDesktops) {
                    Text("Windows on other desktops")
                    Text("Includes full-screen windows.")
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
        } footer: {
            EmptyView()
        }
    }

    private static func title(forDelay delay: TimeInterval) -> String {
        delay == 0 ? "No delay" : "\(delay.formatted(.number.precision(.fractionLength(1)))) seconds"
    }

    // MARK: Shortcut

    private var shortcutRow: some View {
        LabeledContent {
            HStack(spacing: Tokens.Space.sm) {
                if shortcut != SwitcherSettings.defaultShortcut, !recorder.isRecording {
                    let standard = SwitcherSettings.defaultShortcut
                    Button { recorder.choose(standard) } label: { Image(systemName: "arrow.counterclockwise") }
                        .buttonStyle(.borderless)
                        .help("Use \(standard.display) again")
                        .accessibilityLabel("Use \(standard.spoken) again")
                }
                Button(action: recorder.start) {
                    Text(fieldText)
                        .font(.system(size: 13, weight: recorder.isRecording && recorder.held.isEmpty ? .regular : .medium))
                        .foregroundStyle(recorder.isRecording && recorder.held.isEmpty ? .secondary : .primary)
                        .frame(minWidth: 120)
                        .padding(.vertical, Tokens.Space.xs)
                        .padding(.horizontal, Tokens.Space.sm)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(recorder.isRecording ? Color.accentColor : Color(nsColor: .separatorColor), lineWidth: recorder.isRecording ? 2 : 1)
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(recorder.isRecording ? "Press a shortcut" : "Shortcut, \(shortcut.spoken)")
                .accessibilityHint("Records another shortcut")
            }
        } label: {
            Text("Switch windows")
            if let refusal = recorder.refusal {
                Text(refusal).foregroundStyle(.red)
            } else {
                Text(recorder.isRecording ? "Press Escape to cancel." : explanation)
                if !recorder.isRecording, let warning = recorder.warning(about: shortcut) {
                    Text(warning).foregroundStyle(.orange)
                }
            }
        }
    }

    private var fieldText: String {
        guard recorder.isRecording else { return shortcut.display }
        return recorder.held.isEmpty ? "Press a shortcut" : recorder.held.symbols + "…"
    }

    private var explanation: String {
        let hold = shortcut.modifiers.symbols
        let usage = "Hold \(hold) and press \(KeyNames.symbol(shortcut.keyCode)). Release \(hold) to switch."
        guard shortcut != SwitcherSettings.defaultShortcut else { return usage }
        return usage + " Other apps no longer receive \(shortcut.display)."
    }
}
