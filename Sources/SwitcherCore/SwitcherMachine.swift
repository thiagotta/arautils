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
        /// The window at this index closed during the session. `asked` when the user closed it, or
        /// quit its app, from the switcher.
        case itemRemoved(at: Int, asked: Bool = false)
        /// Select this index directly (pointer hover, row navigation).
        case select(Int)
        /// Switch to this index now and close the session (click).
        case activate(Int)
        /// Act on the window at this index, or on the selected one when nil.
        case act(WindowAction, at: Int?)
        /// An action on the window at this index had no effect.
        case actionHadNoEffect(at: Int)
        /// Start searching: from now on the hold modifier no longer matters.
        case beginSearch
        /// The search found something else. Indices now count these results.
        case resultsChanged(count: Int, selection: Int?)
        /// Return while searching.
        case confirm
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
        /// Act on the window at this index.
        case perform(WindowAction, at: Int)
        /// Show whether releasing the hold modifier will switch to the selection.
        case setArmed(Bool)
        /// Put a search field on the panel, which is on screen, and give it the keyboard.
        case beginSearch
        /// The session closed: hide the panel, release session keys, stop timers.
        case endSession
    }

    public private(set) var phase: Phase = .idle
    public private(set) var count = 0
    public private(set) var selection: Int?
    /// Whether releasing the hold modifier switches to the selection. An action disarms it, so
    /// that a window just minimised is not brought straight back; choosing a window arms it.
    public private(set) var isArmed = true
    /// Whether the user is searching. The session then ends only by choosing or cancelling.
    public private(set) var isSearching = false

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
            return (phase == .visible && next != current ? [.select(next)] : []) + arm()

        case (.pending, .showDelayElapsed):
            phase = .visible
            return [.present(selection: selection)]

        case (.visible, .showDelayElapsed):
            return []

        case (_, .beginSearch):
            guard !isSearching else { return [] }
            isSearching = true
            let show: [Effect] = phase == .pending ? [.present(selection: selection)] : []
            phase = .visible
            return show + arm() + [.beginSearch]

        case (_, .resultsChanged(let newCount, let newSelection)):
            guard isSearching else { return [] }
            count = max(0, newCount)
            selection = newSelection.flatMap { (0..<count).contains($0) ? $0 : nil }
            return []

        case (_, .confirm):
            guard isSearching, let chosen = selection else { return [] }
            reset()
            return [.commit(chosen), .endSession]

        case (_, .holdReleased) where isSearching:
            return []

        case (_, .holdReleased):
            let chosen = isArmed ? selection : nil
            reset()
            return (chosen.map { [.commit($0)] } ?? []) + [.endSession]

        case (_, .cancel):
            reset()
            return [.endSession]

        case (_, .select(let index)):
            guard index >= 0, index < count, index != selection else { return [] }
            selection = index
            return (phase == .visible ? [.select(index)] : []) + arm()

        case (.visible, .act(let action, let requested)):
            guard let index = requested ?? selection, index >= 0, index < count else { return [] }
            var effects: [Effect] = []
            if index != selection {
                selection = index
                effects.append(.select(index))
            }
            // While searching there is no release that could switch.
            if isArmed, !isSearching {
                isArmed = false
                effects.append(.setArmed(false))
            }
            return effects + [.perform(action, at: index)]

        case (.pending, .act):
            // The user has not seen which window is selected yet.
            return []

        case (_, .actionHadNoEffect(let index)):
            return index == selection ? arm() : []

        case (_, .activate(let index)):
            guard index >= 0, index < count else { return [] }
            reset()
            return [.commit(index), .endSession]

        case (_, .itemRemoved(let index, let asked)):
            guard index >= 0, index < count else { return [] }
            // The next window takes the ring without having been chosen. The ring may have been
            // armed again in the meantime, when the window took long to go.
            let disarms = asked && index == selection && isArmed
            if disarms { isArmed = false }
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
            guard phase == .visible else { return [] }
            return [.removeItem(at: index, selection: selection)] + (disarms ? [.setArmed(false)] : [])
        }
    }

    private mutating func arm() -> [Effect] {
        guard !isArmed else { return [] }
        isArmed = true
        return phase == .visible ? [.setArmed(true)] : []
    }

    private mutating func reset() {
        isArmed = true
        isSearching = false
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
