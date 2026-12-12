/// The switching session as a pure state machine.
///
/// It knows only how many windows are on offer and which index is selected. Inputs come from the
/// keyboard and timers; the effects it returns are carried out by `SwitcherCoordinator`.
public struct SwitcherMachine: Equatable, Sendable {
    public enum Direction: Sendable { case forward, backward }

    public enum Phase: Equatable, Sendable {
        /// No session.
        case idle
        /// A session is open but the panel is not shown yet (within the show delay).
        case pending
        /// A session is open and the panel is on screen.
        case visible
    }

    public enum Input: Equatable, Sendable {
        /// The trigger shortcut was pressed. `itemCount` and `firstHasFocus` describe the catalog
        /// and are used only when this opens a session.
        case trigger(Direction, itemCount: Int, firstHasFocus: Bool)
        /// An in-session navigation key was pressed.
        case move(Direction)
        /// The hold modifier is no longer down.
        case holdReleased
        /// Escape.
        case cancel
        /// The show delay ran out.
        case showDelayElapsed
        /// The window at this index closed during the session.
        case itemRemoved(at: Int)
        /// Select this index directly (pointer hover, row navigation).
        case select(Int)
        /// Switch to this index now and close the session (click).
        case activate(Int)
    }

    public enum Effect: Equatable, Sendable {
        /// A session opened: capture session keys, watch the hold modifier, start the show delay.
        case beginSession
        /// Put the panel on screen with this selection (nil when there is nothing to list).
        case present(selection: Int?)
        /// Move the visible selection.
        case select(Int)
        /// Remove a tile from the visible panel and apply the resulting selection.
        case removeItem(at: Int, selection: Int?)
        /// Switch to the window at this index.
        case commit(Int)
        /// The session closed: hide the panel, release session keys, stop timers.
        case endSession
    }

    public private(set) var phase: Phase = .idle
    public private(set) var count = 0
    public private(set) var selection: Int?

    public init() {}

    public var isOpen: Bool { phase != .idle }

    public mutating func handle(_ input: Input) -> [Effect] {
        switch (phase, input) {
        case (.idle, .trigger(let direction, let itemCount, let firstHasFocus)):
            count = max(0, itemCount)
            selection = Self.initialSelection(direction, count: count, firstHasFocus: firstHasFocus)
            phase = .pending
            return [.beginSession]

        case (.idle, _):
            return []

        case (_, .trigger(let direction, _, _)), (_, .move(let direction)):
            guard let current = selection, count > 0 else { return [] }
            let next = (current + (direction == .forward ? 1 : count - 1)) % count
            selection = next
            return phase == .visible && next != current ? [.select(next)] : []

        case (.pending, .showDelayElapsed):
            phase = .visible
            return [.present(selection: selection)]

        case (.visible, .showDelayElapsed):
            return []

        case (_, .holdReleased):
            let chosen = selection
            reset()
            return (chosen.map { [.commit($0)] } ?? []) + [.endSession]

        case (_, .cancel):
            reset()
            return [.endSession]

        case (_, .select(let index)):
            guard index >= 0, index < count, index != selection else { return [] }
            selection = index
            return phase == .visible ? [.select(index)] : []

        case (_, .activate(let index)):
            guard index >= 0, index < count else { return [] }
            reset()
            return [.commit(index), .endSession]

        case (_, .itemRemoved(let index)):
            guard index >= 0, index < count else { return [] }
            count -= 1
            if count == 0 {
                selection = nil
            } else if let current = selection {
                if index < current {
                    selection = current - 1
                } else if index == current {
                    selection = min(current, count - 1)
                }
            }
            return phase == .visible ? [.removeItem(at: index, selection: selection)] : []
        }
    }

    private mutating func reset() {
        phase = .idle
        count = 0
        selection = nil
    }

    private static func initialSelection(_ direction: Direction, count: Int, firstHasFocus: Bool) -> Int? {
        guard count > 0 else { return nil }
        switch direction {
        case .forward: return firstHasFocus && count > 1 ? 1 : 0
        case .backward: return count - 1
        }
    }
}
