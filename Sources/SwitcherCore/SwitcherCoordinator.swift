import AraCore
import Foundation

/// Runs switching sessions: feeds keyboard and timer events to `SwitcherMachine` and carries out
/// its effects against the injected presenter, focuser and input.
@MainActor
public final class SwitcherCoordinator {
    public struct Configuration: Sendable {
        /// Delay between the trigger key press and the panel appearing.
        public var showDelay: TimeInterval = 0.1
        /// How often the physical hold state is re-checked while a session is open, as a safety
        /// net for release events the system drops.
        public var holdPollInterval: TimeInterval = 0.03
        public init() {}
    }

    private let catalog: CatalogProviding
    private let presenter: SwitcherPresenting
    private let focuser: WindowFocusing
    private let input: SessionInput
    private let scheduler: Scheduling
    private let configuration: Configuration

    private var machine = SwitcherMachine()
    private var items: [WindowSnapshot] = []
    private var focusedAtStart: WindowID?
    private var pressedAt: TimeInterval = 0
    private var showTimer: Cancellable?
    private var pollTimer: Cancellable?

    public init(
        catalog: CatalogProviding, presenter: SwitcherPresenting, focuser: WindowFocusing,
        input: SessionInput, scheduler: Scheduling, configuration: Configuration = Configuration()
    ) {
        self.catalog = catalog
        self.presenter = presenter
        self.focuser = focuser
        self.input = input
        self.scheduler = scheduler
        self.configuration = configuration
    }

    public var isSessionOpen: Bool { machine.isOpen }

    // MARK: Inputs

    /// The trigger shortcut was pressed. `pressedAt` is the key press time on `Scheduling.now`'s clock.
    public func trigger(_ direction: SwitcherMachine.Direction, pressedAt: TimeInterval? = nil) {
        let span = PerfSpan("switcher.trigger")
        if !machine.isOpen {
            items = catalog.orderedWindows
            focusedAtStart = catalog.focusedWindow
            self.pressedAt = min(pressedAt ?? scheduler.now, scheduler.now)
            catalog.requestRefresh()
        }
        let firstHasFocus = items.first.map { $0.id == focusedAtStart } ?? false
        run(.trigger(direction, itemCount: items.count, firstHasFocus: firstHasFocus))
        span.end()
        // A release that happened before this handler ran would otherwise be lost.
        checkHold()
    }

    public func move(_ direction: SwitcherMachine.Direction) {
        run(.move(direction))
        checkHold()
    }

    public func cancel() {
        run(.cancel)
    }

    /// The modifier watcher saw the hold modifier change.
    public func holdChanged(isDown: Bool) {
        if !isDown { run(.holdReleased) }
    }

    /// The catalog changed; drop windows that closed from an open session.
    public func catalogDidChange() {
        guard machine.isOpen else { return }
        let alive = Set(catalog.orderedWindows.map(\.id))
        for index in items.indices.reversed() where !alive.contains(items[index].id) {
            items.remove(at: index)
            run(.itemRemoved(at: index))
        }
    }

    /// Ends any open session without switching, for example when a permission is revoked.
    public func abort() {
        run(.cancel)
    }

    // MARK: Effects

    private func run(_ machineInput: SwitcherMachine.Input) {
        for effect in machine.handle(machineInput) { perform(effect) }
    }

    private func perform(_ effect: SwitcherMachine.Effect) {
        switch effect {
        case .beginSession:
            input.sessionDidBegin()
            let remaining = max(0, configuration.showDelay - (scheduler.now - pressedAt))
            showTimer = scheduler.after(remaining) { [weak self] in self?.run(.showDelayElapsed) }
            pollTimer = scheduler.every(configuration.holdPollInterval) { [weak self] in self?.checkHold() }

        case .present(let selection):
            let span = PerfSpan("switcher.present")
            presenter.present(items: items, selection: selection)
            span.end()

        case .select(let index):
            let span = PerfSpan("switcher.select")
            presenter.select(index)
            span.end()

        case .removeItem(let index, let selection):
            presenter.remove(at: index, selection: selection)

        case .commit(let index):
            guard items.indices.contains(index) else { return }
            let target = items[index]
            // Committing to the window that already has focus must change nothing.
            guard target.id != focusedAtStart || target.isMinimized || target.isAppHidden else { return }
            let span = PerfSpan("switcher.commit")
            focuser.focus(target)
            span.end()

        case .endSession:
            showTimer?.cancel()
            pollTimer?.cancel()
            showTimer = nil
            pollTimer = nil
            presenter.dismiss()
            input.sessionDidEnd()
            items = []
            focusedAtStart = nil
        }
    }

    private func checkHold() {
        if machine.isOpen, !input.isHoldDown { run(.holdReleased) }
    }
}
