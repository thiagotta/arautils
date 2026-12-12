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
    private var panel: SwitcherPanelController?
    private var coordinator: SwitcherCoordinator?

    private(set) var isRunning = false

    /// Starts tracking windows and registers the shortcut. Requires Accessibility.
    @discardableResult
    func start() -> Bool {
        guard !isRunning else { return true }

        let panel = self.panel ?? SwitcherPanelController(icon: { [icons] pid in icons.icon(for: pid) })
        self.panel = panel
        let focuser = WindowFocuser(element: { [source] id in source.element(for: id) })
        var configuration = SwitcherCoordinator.Configuration()
        configuration.showDelay = Tokens.Motion.showDelay
        let coordinator = SwitcherCoordinator(
            catalog: source, presenter: panel, focuser: focuser, input: keyboard, scheduler: scheduler,
            configuration: configuration
        )
        self.coordinator = coordinator

        source.onAppTracked = { [icons] application in icons.warm(application) }
        source.onChange = { [weak coordinator] in coordinator?.catalogDidChange() }
        keyboard.onTrigger = { [weak coordinator] direction, time in coordinator?.trigger(direction, pressedAt: time) }
        keyboard.onMove = { [weak coordinator] direction in coordinator?.move(direction) }
        keyboard.onCancel = { [weak coordinator] in coordinator?.cancel() }
        keyboard.onHoldChanged = { [weak coordinator] isDown in coordinator?.holdChanged(isDown: isDown) }

        source.start()
        guard keyboard.activate() else {
            stop()
            return false
        }
        isRunning = true
        Log.switcher.info("Switcher started")
        return true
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
