import AppKit
import AraCore
import AraDesign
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
    private var panel: SwitcherPanelController?
    private var coordinator: SwitcherCoordinator?

    private(set) var isRunning = false
    private(set) var settings = SwitcherSettings()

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
            thumbnails: thumbnails, actions: actor
        )
        self.coordinator = coordinator
        applySettings()

        source.onAppTracked = { [icons] application in icons.warm(application) }
        source.onChange = { [weak coordinator] in coordinator?.catalogDidChange() }
        keyboard.onTrigger = { [weak coordinator] direction, time in coordinator?.trigger(direction, pressedAt: time) }
        keyboard.onMove = { [weak coordinator] direction in coordinator?.move(direction) }
        keyboard.onStepBack = { [weak coordinator] in coordinator?.stepBack() }
        keyboard.onMoveRows = { [weak coordinator] delta in coordinator?.moveRows(delta) }
        keyboard.onCancel = { [weak coordinator] in coordinator?.cancel() }
        keyboard.onAction = { [weak coordinator] action in coordinator?.act(action) }
        keyboard.onHoldChanged = { [weak coordinator] isDown in coordinator?.holdChanged(isDown: isDown) }
        panel.onPointerMoved = { [weak coordinator] index in coordinator?.pointerMoved(over: index) }
        panel.onPointerActivated = { [weak coordinator] index in coordinator?.pointerActivated(index) }
        panel.onAction = { [weak coordinator] action, index in coordinator?.act(action, at: index) }
        panel.onClickOutside = { [weak coordinator] in coordinator?.pointerClickedOutside() }

        source.start()
        guard keyboard.activate() else {
            stop()
            return false
        }
        isRunning = true
        Log.switcher.info("Switcher started")
        return true
    }

    /// Uses these settings from the next time the switcher opens. The shortcut is set separately,
    /// because macOS can refuse it.
    func apply(_ settings: SwitcherSettings) {
        self.settings = settings
        applySettings()
    }

    private func applySettings() {
        let metrics = TileMetrics(size: settings.size)
        panel?.metrics = metrics
        var configuration = SwitcherCoordinator.Configuration()
        configuration.filter = settings.filter
        configuration.showDelay = settings.showDelay
        configuration.thumbnailPixelHeight = Int(metrics.slotHeights.max() ?? 112) * 2
        coordinator?.configuration = configuration
    }

    /// Returns false, and keeps the old shortcut, when macOS refuses the new one.
    func setShortcut(_ shortcut: KeyCombo) -> Bool {
        coordinator?.abort()
        if keyboard.setShortcut(shortcut) { return true }
        if isRunning, !keyboard.isActive { stop() }
        return false
    }

    /// Lets go of the shortcut while a new one is being recorded, so that it can be pressed.
    func setShortcutPaused(_ paused: Bool) -> Bool {
        guard isRunning else { return true }
        coordinator?.abort()
        if paused {
            keyboard.deactivate()
            return true
        }
        return keyboard.activate()
    }

    func stop() {
        coordinator?.abort()
        keyboard.deactivate()
        source.stop()
        coordinator = nil
        if isRunning { Log.switcher.info("Switcher stopped") }
        isRunning = false
    }
}
