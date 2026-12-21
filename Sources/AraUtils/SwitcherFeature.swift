import AppKit
import AraCore
import AraDesign
import AraPlatform
import SwitcherCore
import SwitcherPlatform
import SwitcherUI

/// Composition root for the window switcher: builds the real adapters and wires them together.
@MainActor
final class SwitcherFeature {
    private let source = AXWindowSource()
    private let icons = AppIconCache()
    private let keyboard = SwitcherKeyboard()
    private let scheduler = MainScheduler()
    private let thumbnails = ThumbnailService()
    private let screens = ScreenLocator()
    private let tabs = BrowserTabService()
    private let badges = DockBadges()
    private let files = FileOpener()
    private let guardian = GuardProcess(executable: GuardProcess.bundled)
    private let takeover: ShortcutTakeover
    private var panel: SwitcherPanelController?
    private var coordinator: SwitcherCoordinator?

    private(set) var isRunning = false
    private(set) var settings = SwitcherSettings()
    private let control: ShortcutControl
    private var tokens: [NSObjectProtocol] = []
    /// The app in front in which the user turned the shortcuts off.
    private(set) var exceptedApp: String?
    /// Optional shortcuts macOS did not give us.
    var unavailable: Set<SwitcherScope> { control.unavailable }
    /// The user wants to allow the browsers whose tabs a search is missing.
    var onAllowTabs: (([String]) -> Void)?
    /// The switcher is about to open, or is open already.
    var onOpen: (() -> Void)?
    /// Called when any of this changed by itself.
    var onStatusChange: (() -> Void)?
    /// Arranges the selected window with the layout keys.
    weak var arranger: WindowArranging?
    /// The windows that are open, whenever that may have changed.
    var onWindowsChanged: ((Set<WindowID>) -> Void)?
    /// Held with the arrows to arrange windows; nil when that is off.
    var layoutModifiers: Modifiers? {
        didSet { keyboard.layoutModifiers = layoutModifiers }
    }

    private static let takenKey = "switcher.takenShortcuts"

    init(defaults: UserDefaults = .standard) {
        let guardian = self.guardian
        let takeover = ShortcutTakeover(system: .init(
            tellGuard: { guardian.tell($0) },
            remembered: { (defaults.array(forKey: Self.takenKey) as? [Int] ?? []).compactMap(Int32.init(exactly:)) },
            remember: { defaults.set($0.map(Int.init), forKey: Self.takenKey) }
        ))
        self.takeover = takeover
        control = ShortcutControl(system: .init(
            register: { [keyboard] in keyboard.activate($0) }, unregister: { [keyboard] in keyboard.deactivate() },
            take: { takeover.take($0) }, replaceable: { Set(SystemShortcuts.replaceable.keys) }
        ))
        guardian.onEnd = { [weak self] in
            // Without a guard, shortcuts of macOS cannot be used. Find out what is left.
            if !takeover.guardEnded() { self?.recheckShortcuts() }
        }
    }

    /// Gives macOS back what an earlier run left switched off. Call it once, at launch.
    func recoverShortcuts() { takeover.recover() }

    /// Starts tracking windows and registers the shortcut. Requires Accessibility.
    @discardableResult
    func start() -> Bool {
        guard !isRunning else { return true }

        let panel = self.panel ?? SwitcherPanelController(icon: { [icons] pid in icons.icon(for: pid) })
        self.panel = panel
        let focuser = WindowFocuser(element: { [source] id in source.element(for: id) })
        let actor = WindowOperator(
            element: { [source] id in source.element(for: id) }, rescan: { [source] pid in source.rescan(pid) }
        )
        let coordinator = SwitcherCoordinator(
            catalog: source, presenter: panel, focuser: focuser, input: keyboard, scheduler: scheduler,
            thumbnails: thumbnails, actions: actor, screens: screens, tabs: tabs, badges: badges, files: files,
            arranger: arranger
        )
        self.coordinator = coordinator
        applySettings()

        source.onAppTracked = { [icons] application in icons.warm(application) }
        source.onChange = { [weak self, weak coordinator, source] in
            coordinator?.catalogDidChange()
            self?.onWindowsChanged?(Set(source.orderedWindows.map(\.id)))
        }
        keyboard.onTrigger = { [weak self, weak coordinator] direction, scope, time in
            self?.onOpen?()
            coordinator?.trigger(direction, scope: scope, pressedAt: time)
        }
        keyboard.onMove = { [weak coordinator] direction in coordinator?.move(direction) }
        keyboard.onStepBack = { [weak coordinator] in coordinator?.stepBack() }
        keyboard.onMoveRows = { [weak coordinator] delta in coordinator?.moveRows(delta) }
        keyboard.onCancel = { [weak coordinator] in coordinator?.cancel() }
        keyboard.onAction = { [weak coordinator] action in coordinator?.act(action) }
        keyboard.onArrange = { [weak coordinator] arrow, otherScreen in _ = coordinator?.arrange(arrow, otherScreen: otherScreen) }
        keyboard.onHoldChanged = { [weak coordinator] isDown in coordinator?.holdChanged(isDown: isDown) }
        keyboard.onDragCancelled = { [source] app, window in
            // Back to where the drag came from, as macOS does when Escape cancels one.
            if let window, let snapshot = source.orderedWindows.first(where: { $0.id == WindowID(window) }) {
                focuser.focus(snapshot)
            } else {
                NSRunningApplication(processIdentifier: app)?.activate()
            }
        }
        panel.onPointerMoved = { [weak coordinator] index in coordinator?.pointerMoved(over: index) }
        panel.onPointerActivated = { [weak coordinator] index in coordinator?.pointerActivated(index) }
        panel.onAction = { [weak coordinator] action, index in coordinator?.act(action, at: index) }
        keyboard.onSearch = { [weak coordinator] in coordinator?.beginSearch() }
        panel.onSearchText = { [weak coordinator] text in coordinator?.searchTextChanged(text) }
        panel.onMove = { [weak coordinator] direction in coordinator?.move(direction) }
        panel.onMoveRows = { [weak coordinator] delta in coordinator?.moveRows(delta) }
        panel.onConfirm = { [weak coordinator] in coordinator?.confirm() }
        panel.onCancel = { [weak coordinator] in coordinator?.cancel() }
        panel.onAllowTabs = { [weak self, weak coordinator] in
            // The question of macOS must not come up behind the panel.
            coordinator?.cancel()
            guard let self else { return }
            // Only those the search named.
            self.onAllowTabs?(self.tabs.undecidedBrowsers)
        }
        panel.onFiles = { [files] urls, answer in files.apps(for: urls, answer) }
        panel.onDrop = { [weak coordinator] urls, index in coordinator?.dropped(urls, at: index) ?? false }
        panel.onClickOutside = { [weak coordinator] in coordinator?.pointerClickedOutside() }

        source.start()
        // So that the first time the switcher opens it has them, too.
        badges.refresh { _ in }
        watchFrontApp()
        guard control.start() else {
            stop()
            return false
        }
        isRunning = true
        Log.switcher.info("Switcher started")
        return true
    }

    /// Opens the switcher with the search field, from the menu.
    func search() {
        onOpen?()
        coordinator?.openSearch()
    }

    // MARK: For arranging windows

    /// The focused window of the app in front, as the catalog knows it.
    var focusedWindow: WindowSnapshot? {
        guard isRunning, let id = source.focusedWindow else { return nil }
        return source.orderedWindows.first { $0.id == id }
    }

    func element(for window: WindowID) -> AXUIElement? { source.element(for: window) }

    func rescan(_ pid: Int32) { source.rescan(pid) }

    /// Offers a layout key to the open switcher. Returns whether its panel is showing and took it.
    func arrangeSelected(_ arrow: Arrow, otherScreen: Bool) -> Bool {
        coordinator?.arrange(arrow, otherScreen: otherScreen) ?? false
    }

    /// Lists the open windows of AraUtils itself.
    func setOwnWindows(_ windows: AppWindows) {
        source.setOwnWindows(Self.facts(of: windows), focused: windows.focused.map { WindowID(UInt32($0.windowNumber)) })
    }

    static func facts(of windows: AppWindows) -> [WindowFacts] {
        windows.open.filter { $0.window.windowNumber > 0 }.map {
            WindowFacts(
                id: WindowID(UInt32($0.window.windowNumber)), pid: ProcessInfo.processInfo.processIdentifier,
                title: $0.title, size: $0.window.frame.size
            )
        }
    }

    // MARK: Shortcuts

    /// Changes one shortcut; nil removes it. Returns false, and keeps the old ones, when macOS
    /// refuses. The switcher stops when not even those work any more.
    func setShortcut(_ shortcut: KeyCombo?, for scope: SwitcherScope) -> Bool {
        coordinator?.abort()
        let isAccepted = control.set(shortcut, for: scope)
        stopIfShortcutIsLost()
        return isAccepted
    }

    /// Lets go of the shortcuts while a new one is being recorded, so that they can be pressed.
    /// Returns false when they could not be had back, and the switcher stopped.
    func setRecording(_ isRecording: Bool) -> Bool {
        let wasRunning = isRunning
        setSuspended(isRecording, .recording)
        return isRunning == wasRunning
    }

    private func setSuspended(_ isSuspended: Bool, _ reason: ShortcutControl.Suspension) {
        let before = control.isSuspended
        control.setSuspended(isSuspended, reason)
        if control.isSuspended != before { coordinator?.abort() }
        stopIfShortcutIsLost()
    }

    private func stopIfShortcutIsLost() {
        if isRunning, !control.isOn { stop() }
    }

    /// Makes sure that shortcuts taken from macOS are still ours.
    func recheckShortcuts() {
        guard control.recheck() else { return }
        coordinator?.abort()
        stopIfShortcutIsLost()
        onStatusChange?()
    }

    private func watchFrontApp() {
        if tokens.isEmpty {
            let center = NSWorkspace.shared.notificationCenter
            tokens = [
                center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
                    let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                    let id = app?.bundleIdentifier, name = app?.localizedName
                    MainActor.assumeIsolated {
                        self?.frontAppChanged(to: id, name: name)
                        self?.recheckShortcuts()
                    }
                },
                center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.recheckShortcuts() }
                },
            ]
        }
        let app = NSWorkspace.shared.frontmostApplication
        frontAppChanged(to: app?.bundleIdentifier, name: app?.localizedName)
    }

    private func frontAppChanged(to bundleID: String?, name: String?) {
        let isExcepted = bundleID.map(settings.apps(treated: .turnsShortcutsOff).contains) ?? false
        let app = isExcepted ? name ?? bundleID : nil
        guard app != exceptedApp else { return }
        exceptedApp = app
        setSuspended(isExcepted, .exceptedApp)
        onStatusChange?()
    }

    /// Uses these settings from the next time the switcher opens. The shortcut is set separately,
    /// because macOS can refuse it.
    func apply(_ settings: SwitcherSettings) {
        self.settings = settings
        applySettings()
        if isRunning { watchFrontApp() }
    }

    private func applySettings() {
        let metrics = TileMetrics(size: settings.size)
        panel?.metrics = metrics
        var configuration = SwitcherCoordinator.Configuration()
        configuration.filter = settings.effectiveFilter
        configuration.findsTabs = settings.findsTabs
        configuration.showDelay = settings.showDelay
        configuration.thumbnailPixelHeight = Int(metrics.slotHeights.max() ?? 112) * 2
        coordinator?.configuration = configuration
    }

    func stop() {
        coordinator?.abort()
        control.stop()
        takeover.release()
        source.stop()
        tokens.forEach(NSWorkspace.shared.notificationCenter.removeObserver)
        tokens = []
        exceptedApp = nil
        coordinator = nil
        if isRunning { Log.switcher.info("Switcher stopped") }
        isRunning = false
    }
}
