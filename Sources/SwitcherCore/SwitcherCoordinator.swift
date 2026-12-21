import AraCore
import CoreGraphics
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
        /// Thumbnails are captured no taller than this, in pixels: the largest slot at 2×.
        public var thumbnailPixelHeight = 224
        /// After the selected window goes and the next one takes its place, action keys are ignored
        /// for this long, so a quick second press cannot hit a window the user did not choose.
        public var settleInterval: TimeInterval = 0.3
        /// A ⇥ this soon after ⇧ is the other half of ⇧⇥, not a step of its own.
        public var shiftTabInterval: TimeInterval = 0.3
        /// The two can also be reported in the opposite order, but then only just.
        public var reversedShiftTabInterval: TimeInterval = 0.05
        /// Which windows are offered, applied when a session opens.
        public var filter = WindowFilter()
        /// How often the badges are read again while a session is open.
        public var badgeInterval: TimeInterval = 2
        /// Whether a search also finds browser tabs.
        public var findsTabs = true
        public init() {}
    }

    private let catalog: CatalogProviding
    private let presenter: SwitcherPresenting
    private let focuser: WindowFocusing
    private let input: SessionInput
    private let scheduler: Scheduling
    private let thumbnails: ThumbnailProviding?
    private let actions: WindowActing?
    private let screens: ScreenLocating?
    private let tabs: BrowserTabProviding?
    private let badges: BadgeProviding?
    private let files: FileOpening?
    private let arranger: WindowArranging?
    /// Changes apply from the next session on.
    public var configuration: Configuration

    private var machine = SwitcherMachine()
    private var items: [WindowSnapshot] = []
    /// What the open session is about.
    private var scope = SwitcherScope.allWindows
    private var focusedAtStart: WindowID?
    /// Apps without windows that only a search finds.
    private var findableApps: [WindowSnapshot] = []
    private var pressedAt: TimeInterval = 0
    private var showTimer: Cancellable?
    private var pollTimer: Cancellable?
    private var badgeTimer: Cancellable?
    /// Whether the user has seen what is selected in this session.
    private var wasPresented = false
    /// What was asked to go away: one window, or an app with all its windows.
    private enum Departure: Hashable {
        case window(WindowID)
        case app(Int32)
    }
    /// Requests to go away that are under way, until it happens or patience runs out.
    private var leaving: [Departure: Cancellable] = [:]
    /// Everything asked to go away in this session, however long it takes.
    private var asked: Set<Departure> = []
    /// The number of the latest request that concerns each window, so that only the latest one can
    /// arm the ring again.
    private var latestRequest: [WindowID: Int] = [:]
    private var requestNumber = 0
    /// When ⇧ last stepped back by itself, until a ⇥ has been counted towards it.
    private var shiftStepAt: TimeInterval?
    /// When ⇧⇥ last stepped back.
    private var backwardTriggerAt: TimeInterval?
    /// Action keys are ignored until then.
    private var settledAt: TimeInterval = 0
    /// Counts sessions, so a thumbnail captured for an earlier session is not shown in this one.
    private var sessionNumber = 0

    /// A search under way. Nothing of it outlives the session, least of all the tabs.
    private struct Search {
        var words: [SearchText.Word] = []
        var query = ""
        var results = SearchResults()
        var tabs: [Int32: [BrowserTab]] = [:]
        /// What was selected before anything was typed.
        var resting: SearchResults.Identity?
    }
    private var search: Search?

    public init(
        catalog: CatalogProviding, presenter: SwitcherPresenting, focuser: WindowFocusing,
        input: SessionInput, scheduler: Scheduling, thumbnails: ThumbnailProviding? = nil,
        actions: WindowActing? = nil, screens: ScreenLocating? = nil, tabs: BrowserTabProviding? = nil,
        badges: BadgeProviding? = nil, files: FileOpening? = nil, arranger: WindowArranging? = nil,
        configuration: Configuration = Configuration()
    ) {
        self.arranger = arranger
        self.catalog = catalog
        self.presenter = presenter
        self.focuser = focuser
        self.input = input
        self.scheduler = scheduler
        self.thumbnails = thumbnails
        self.actions = actions
        self.screens = screens
        self.tabs = tabs
        self.badges = badges
        self.files = files
        self.configuration = configuration
    }

    public var isSessionOpen: Bool { machine.isOpen }

    // MARK: Inputs

    /// A trigger shortcut was pressed. `pressedAt` is the key press time on `Scheduling.now`'s clock.
    /// While a session is open, the shortcuts of other scopes do nothing.
    public func trigger(
        _ direction: SwitcherMachine.Direction, scope: SwitcherScope = .allWindows, pressedAt: TimeInterval? = nil
    ) {
        guard !machine.isOpen || scope == self.scope else { return checkHold() }
        let span = PerfSpan("switcher.trigger")
        settledAt = 0
        if !machine.isOpen { prepareSession(scope, pressedAt: pressedAt) }
        if machine.phase == .visible, direction == .backward {
            let isSameStep = shiftStepAt.map { scheduler.now - $0 <= configuration.shiftTabInterval } ?? false
            shiftStepAt = nil
            if isSameStep {
                span.end()
                checkHold()
                return
            }
            backwardTriggerAt = scheduler.now
        } else {
            shiftStepAt = nil
        }
        run(triggerInput(direction))
        span.end()
        // A release that happened before this handler ran would otherwise be lost.
        checkHold()
    }

    private func prepareSession(_ scope: SwitcherScope, pressedAt: TimeInterval? = nil) {
        self.scope = scope
        items = windows(for: scope)
        if scope == .allWindows, configuration.filter.showsAppsWithoutWindows {
            items += catalog.appsWithoutWindows.filter { configuration.filter.admits($0) }
        }
        findableApps = []
        updateFindableApps()
        focusedAtStart = catalog.focusedWindow
        wasPresented = false
        // Without any window the app in front comes first, and is where the user is.
        if let first = items.first, first.isApp, first.pid == catalog.frontmostApp { focusedAtStart = first.id }
        self.pressedAt = min(pressedAt ?? scheduler.now, scheduler.now)
        catalog.requestRefresh()
    }

    /// Apps that have lost their last window meanwhile can be found, too. One that has opened a
    /// window since stays, because that window is not part of this session. Returns whether
    /// anything changed.
    @discardableResult
    private func updateFindableApps() -> Bool {
        guard scope == .allWindows else { return false }
        let current = catalog.appsWithoutWindows, listed = Set(items.map(\.pid))
        var apps = current.filter { configuration.filter.admits($0) && !listed.contains($0.pid) }
        let found = Set(apps.map(\.id))
        apps += findableApps.filter { !found.contains($0.id) && catalog.isRunning($0.pid) }
            .map { app in current.first { $0.id == app.id } ?? app }
        guard apps != findableApps else { return false }
        findableApps = apps
        return true
    }

    private func triggerInput(_ direction: SwitcherMachine.Direction) -> SwitcherMachine.Input {
        let firstHasFocus = items.first.map { $0.id == focusedAtStart } ?? false
        return .trigger(direction, itemCount: items.count, firstHasFocus: firstHasFocus)
    }

    private func windows(for scope: SwitcherScope) -> [WindowSnapshot] {
        let admitted = catalog.orderedWindows.filter { configuration.filter.admits($0, for: scope) }
        switch scope {
        case .allWindows:
            return admitted
        case .activeApp:
            let app = catalog.frontmostApp
            return admitted.filter { $0.pid == app }
        case .screen:
            guard let here = screens?.windowsOnActiveScreen(among: admitted.map(\.id)) else { return admitted }
            return admitted.filter { here.contains($0.id) }
        }
    }

    /// ⇧ was pressed: step back at once, unless it belongs to a ⇧⇥ that was already counted.
    /// Before the panel shows there is nothing to step through yet.
    public func stepBack() {
        guard machine.phase == .visible, search == nil else { return }
        let isCounted = backwardTriggerAt.map {
            scheduler.now - $0 <= configuration.reversedShiftTabInterval
        } ?? false
        backwardTriggerAt = nil
        guard !isCounted else { return }
        shiftStepAt = scheduler.now
        move(.backward)
    }

    public func move(_ direction: SwitcherMachine.Direction) {
        settledAt = 0
        run(.move(direction))
        checkHold()
    }

    /// ↑ or ↓: move to the nearest tile in the previous or next row. Needs the layout, so it does
    /// nothing before the panel is on screen.
    public func moveRows(_ delta: Int) {
        if machine.phase == .visible, let current = machine.selection {
            settledAt = 0
            if let target = presenter.index(from: current, movingRows: delta) {
                run(.select(target))
            } else if search != nil {
                run(.move(delta > 0 ? .forward : .backward))
            }
        }
        checkHold()
    }

    public func cancel() {
        run(.cancel)
    }

    /// The pointer moved onto the tile at `index`.
    public func pointerMoved(over index: Int) {
        guard machine.phase == .visible else { return }
        settledAt = 0
        run(.select(index))
    }

    /// The tile at `index` was clicked.
    public func pointerActivated(_ index: Int) {
        guard machine.phase == .visible else { return }
        run(.activate(index))
    }

    /// Files were dropped on the tile at `index`. Returns whether they go anywhere.
    public func dropped(_ urls: [URL], at index: Int) -> Bool {
        guard machine.phase == .visible, let files, let window = window(at: index), !urls.isEmpty else { return false }
        run(.cancel)
        files.open(urls, in: window.pid)
        return true
    }

    /// A click landed outside the panel.
    public func pointerClickedOutside() {
        guard machine.phase == .visible else { return }
        run(.cancel)
    }

    /// Act on the selected window, or on the one at `index`.
    public func act(_ action: WindowAction, at index: Int? = nil) {
        guard index != nil || scheduler.now >= settledAt else { return }
        // Among search results there are tabs, which are no windows.
        if search != nil, (index ?? machine.selection).flatMap(window(at:)) == nil { return }
        let span = PerfSpan("switcher.action")
        run(.act(action, at: index))
        span.end()
        checkHold()
    }

    /// The layout keys were pressed. Returns false when the panel is not on screen, and the window
    /// in front is meant instead.
    public func arrange(_ arrow: Arrow, otherScreen: Bool) -> Bool {
        guard machine.phase == .visible else { return false }
        act(.arrange(arrow, otherScreen: otherScreen))
        return true
    }

    /// The modifier watcher saw the hold modifier change.
    public func holdChanged(isDown: Bool) {
        if machine.isOpen { Log.switcher.notice("Hold \(isDown ? "down" : "up", privacy: .public), as the event tap says") }
        if !isDown { run(.holdReleased) }
    }

    /// The catalog changed: in an open session, drop windows that closed and show the new state of
    /// the others. Order, titles and desktops stay as they were when the session opened.
    public func catalogDidChange() {
        let current = catalog.orderedWindows
        let alive = Set(current.map(\.id))
        thumbnails?.prune(keeping: alive)
        guard machine.isOpen else { return }
        let selected = machine.selection.flatMap(window(at:))?.id
        var hasRemoved = false
        // An app keeps its place while it runs, even if it opens a window now.
        func isGone(_ item: WindowSnapshot) -> Bool { item.isApp ? !catalog.isRunning(item.pid) : !alive.contains(item.id) }
        for index in items.indices.reversed() where isGone(items[index]) {
            let window = items.remove(at: index)
            leaving.removeValue(forKey: .window(window.id))?.cancel()
            if !items.contains(where: { $0.pid == window.pid }) { leaving.removeValue(forKey: .app(window.pid))?.cancel() }
            if window.id == selected { settledAt = scheduler.now + configuration.settleInterval }
            hasRemoved = true
            guard search == nil else { continue }
            run(.itemRemoved(at: index, asked: asked.contains(.window(window.id)) || asked.contains(.app(window.pid))))
        }
        let latest = Dictionary((current + catalog.appsWithoutWindows).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for index in items.indices {
            guard let window = latest[items[index].id] else { continue }
            var item = items[index]
            item.isMinimized = window.isMinimized
            item.isAppHidden = window.isAppHidden
            item.isFullscreen = window.isFullscreen
            guard item != items[index] else { continue }
            items[index] = item
            guard machine.phase == .visible else { continue }
            if let shown = search?.results.windows.firstIndex(where: { $0.window.id == item.id }) {
                search?.results.windows[shown].window = item
                presenter.update(item, at: shown)
            } else if search == nil {
                presenter.update(item, at: index)
            }
        }
        let hasFewerApps = findableApps.contains(where: isGone)
        if updateFindableApps() || hasRemoved, search != nil {
            updateResults(keepsSelection: true, afterRemoval: hasRemoved || hasFewerApps)
        }
    }

    // MARK: Search

    /// Turns the open session into a search.
    public func beginSearch() {
        guard machine.isOpen else { return }
        run(.beginSearch)
    }

    /// Opens the switcher searching, without any key held.
    public func openSearch() {
        if !machine.isOpen {
            prepareSession(.allWindows)
            run(triggerInput(.forward))
        }
        run(.beginSearch)
    }

    /// The text in the search field changed. The best match is selected.
    public func searchTextChanged(_ text: String) {
        guard let current = search else { return }
        let words = SearchText.words(of: text)
        guard words != current.words else { return }
        // Where clearing the text comes back to.
        if current.words.isEmpty { search?.resting = machine.selection.flatMap(current.results.identity) ?? current.resting }
        let span = PerfSpan("switcher.search")
        search?.words = words
        search?.query = text
        updateResults(keepsSelection: false)
        span.end()
    }

    /// Return: go to the selected result.
    public func confirm() { run(.confirm) }

    /// The window at an index of what is shown, or nil when that is a tab or nothing.
    private func window(at index: Int) -> WindowSnapshot? {
        if let search { return search.results.window(at: index) }
        return items.indices.contains(index) ? items[index] : nil
    }

    private func startSearch() {
        showTimer?.cancel()
        pollTimer?.cancel()
        var search = Search()
        search.results = WindowSearch.run("", windows: items, tabs: [])
        search.resting = machine.selection.flatMap(search.results.identity)
        self.search = search
        let provider = configuration.findsTabs ? tabs : nil
        presenter.beginSearch(held: input.searchDidBegin(), includesTabs: provider != nil)

        guard let provider else { return }
        // Browsers without a window in this session have no tabs in it either. Of the others all
        // windows count, or a tab could be taken for one of the wrong window.
        let apps = Set(items.map(\.pid))
        let session = sessionNumber
        provider.load(catalog.orderedWindows.filter { apps.contains($0.pid) }, deliver: { [weak self] pid, tabs in
            guard let self, self.sessionNumber == session, self.search != nil else { return }
            self.search?.tabs[pid] = tabs
            self.updateResults(keepsSelection: true)
        }, undecided: { [weak self] browsers in
            guard let self, self.sessionNumber == session, self.search != nil else { return }
            self.presenter.offerTabs(of: browsers)
        })
    }

    private func updateResults(keepsSelection: Bool, afterRemoval: Bool = false) {
        guard let search else { return }
        let results = WindowSearch.run(search.query, windows: items, apps: findableApps, tabs: findableTabs(search.tabs))
        guard results != search.results else { return }
        let previous = machine.selection
        var selection: Int?
        if keepsSelection, let previous, let identity = search.results.identity(at: previous) {
            // Its neighbour when it has gone itself.
            selection = results.index(of: identity) ?? min(previous, results.count - 1)
        } else if results.isFiltered {
            selection = results.best
        } else {
            selection = search.resting.flatMap(results.index) ?? 0
        }
        if results.count == 0 { selection = nil }
        self.search?.results = results
        run(.resultsChanged(count: results.count, selection: selection))
        presenter.show(results, selection: selection, afterRemoval: afterRemoval)
    }

    /// The tabs of windows in this session, in the order of the windows.
    private func findableTabs(_ tabs: [Int32: [BrowserTab]]) -> [BrowserTab] {
        guard !tabs.isEmpty else { return [] }
        let places = Dictionary(items.enumerated().map { ($0.element.id, $0.offset) }, uniquingKeysWith: { first, _ in first })
        let apps = Dictionary(items.enumerated().map { ($0.element.pid, $0.offset) }, uniquingKeysWith: { first, _ in first })
        // Browsers that also have windows which are not in this session.
        let mixed = Set(catalog.orderedWindows.filter { places[$0.id] == nil }.map(\.pid))
        return tabs.values.joined()
            .compactMap { tab -> (tab: BrowserTab, place: Int)? in
                if let window = tab.window { return places[window].map { (tab, $0) } }
                // It is unknown which window this is. It may be one that is left out; otherwise it
                // counts as the browser's latest.
                return mixed.contains(tab.pid) ? nil : apps[tab.pid].map { (tab, $0) }
            }
            .sorted { ($0.place, $0.tab.position) < ($1.place, $1.tab.position) }
            .map(\.tab)
    }

    /// Goes to a tab: its window comes to the front like any other, and the browser changes tabs.
    private func open(_ tab: BrowserTab) {
        let window = tab.window.flatMap { id in items.first { $0.id == id } }
        tabs?.open(tab, raisesWindow: window == nil)
        if let window { focus(window) }
    }

    private func focus(_ target: WindowSnapshot) {
        // Committing to the window that already has focus must change nothing.
        // An app in front without a window can still be asked for one, but not by a blind tap.
        guard target.id != focusedAtStart || target.isApp && wasPresented || target.isMinimized || target.isAppHidden || target.otherSpace != nil else { return }
        let span = PerfSpan("switcher.commit")
        focuser.focus(target)
        span.end()
    }

    /// Ends any open session without switching, for example when a permission is revoked.
    public func abort() {
        run(.cancel)
    }

    // MARK: Effects

    private func run(_ machineInput: SwitcherMachine.Input) {
        lastInput = machineInput
        for effect in machine.handle(machineInput) { perform(effect) }
    }

    /// For the log: what ended a session.
    private var lastInput: SwitcherMachine.Input?
    /// The hold modifier as polling last saw it, so that only changes are logged.
    private var polledHold: Bool?

    private func perform(_ effect: SwitcherMachine.Effect) {
        switch effect {
        case .beginSession:
            sessionNumber += 1
            polledHold = nil
            Log.switcher.notice("Session \(self.sessionNumber, privacy: .public) began")
            input.sessionDidBegin(scope)
            let remaining = max(0, configuration.showDelay - (scheduler.now - pressedAt))
            showTimer = scheduler.after(remaining) { [weak self] in self?.run(.showDelayElapsed) }
            pollTimer = scheduler.every(configuration.holdPollInterval) { [weak self] in self?.checkHold() }
            refreshBadges()
            if badges != nil {
                badgeTimer = scheduler.every(configuration.badgeInterval) { [weak self] in self?.refreshBadges() }
            }

        case .present(let selection):
            wasPresented = true
            let span = PerfSpan("switcher.present")
            let provider = thumbnails.flatMap { $0.isEnabled ? $0 : nil }
            let cached = provider.map { provider in
                items.reduce(into: [WindowID: CGImage]()) { images, window in
                    images[window.id] = provider.cached(for: window.id)
                }
            }
            presenter.setBadges(badges?.badges ?? [:])
            presenter.present(items: items, selection: selection, thumbnails: cached)
            span.end()
            if let provider { refreshThumbnails(from: provider, around: selection ?? 0) }

        case .select(let index):
            let span = PerfSpan("switcher.select")
            presenter.select(index)
            span.end()

        case .removeItem(let index, let selection):
            presenter.remove(at: index, selection: selection)

        case .commit(let index):
            // The keyboard goes back first, or giving it back could take it from the chosen window.
            if search != nil { presenter.dismiss() }
            if let tab = search?.results.tab(at: index) {
                open(tab)
            } else if let target = window(at: index) {
                focus(target)
            }

        case .beginSearch:
            startSearch()

        case .setArmed(let isArmed):
            presenter.setArmed(isArmed)

        case .perform(let action, let index):
            perform(action, at: index)

        case .endSession:
            Log.switcher.notice("Session \(self.sessionNumber, privacy: .public) ended by \(self.lastInput.map { String(describing: $0) } ?? "?", privacy: .public)")
            leaving.values.forEach { $0.cancel() }
            leaving = [:]
            asked = []
            latestRequest = [:]
            settledAt = 0
            shiftStepAt = nil
            backwardTriggerAt = nil
            showTimer?.cancel()
            pollTimer?.cancel()
            showTimer = nil
            pollTimer = nil
            badgeTimer?.cancel()
            badgeTimer = nil
            thumbnails?.cancelRefresh()
            if search != nil { tabs?.cancelLoading() }
            search = nil
            presenter.dismiss()
            input.sessionDidEnd()
            items = []
            findableApps = []
            focusedAtStart = nil
        }
    }

    private func perform(_ action: WindowAction, at index: Int) {
        guard let window = window(at: index) else { return }
        let send: (@escaping @MainActor (Bool) -> Void) -> Void
        if case .arrange(let arrow, let otherScreen) = action {
            guard let arranger else { return }
            send = { arranger.arrange(arrow, otherScreen: otherScreen, window: window, completion: $0) }
        } else {
            guard let actions else { return }
            send = { actions.perform(action, on: window, completion: $0) }
        }
        // Focus may move as a result, so going back to the first window is a switch like any other.
        focusedAtStart = nil
        let departure: Departure? = switch action {
        case .close: .window(window.id)
        case .quitApp: .app(window.pid)
        case .minimize, .fullscreen, .hideApp, .arrange: nil
        }
        // Asking again could press a button in the question the app is about to show.
        if let departure, leaving[departure] != nil { return }
        if action == .close, leaving[.app(window.pid)] != nil { return }

        requestNumber += 1
        let request = requestNumber
        let concerned = action == .hideApp || action == .quitApp ? items.filter { $0.pid == window.pid } : [window]
        let previous = latestRequest
        for window in concerned { latestRequest[window.id] = request }
        if let departure, let patience = action.patience {
            asked.insert(departure)
            leaving[departure] = scheduler.after(patience) { [weak self] in
                self?.leaving[departure] = nil
                self?.armIfNothingCame(of: request)
            }
        }
        let session = sessionNumber
        send { [weak self] accepted in
            guard !accepted, let self, self.sessionNumber == session else { return }
            if let departure {
                self.leaving.removeValue(forKey: departure)?.cancel()
                self.asked.remove(departure)
            }
            self.armIfNothingCame(of: request)
            // A refused request changed nothing, so an earlier one still under way counts again.
            for window in concerned where self.latestRequest[window.id] == request {
                self.latestRequest[window.id] = previous[window.id]
            }
        }
    }

    /// Nothing came of this request. If it is the latest that concerns the selected window, releasing
    /// the hold modifier goes there: perhaps its app is asking a question.
    private func armIfNothingCame(of request: Int) {
        guard machine.isOpen, let index = machine.selection, let selected = window(at: index) else { return }
        guard latestRequest[selected.id] == request,
              leaving[.window(selected.id)] == nil, leaving[.app(selected.pid)] == nil
        else { return }
        run(.actionHadNoEffect(at: index))
    }

    /// Captures what the user is looking at first: windows nearest the selection, then outwards.
    /// Minimised and hidden windows, and windows on other Spaces, are not on screen, so they keep
    /// whatever image they had.
    private func refreshThumbnails(from provider: ThumbnailProviding, around selection: Int) {
        let wanted = items.enumerated()
            .filter { !$0.element.isApp && !$0.element.isMinimized && !$0.element.isAppHidden && $0.element.otherSpace == nil }
            .sorted { abs($0.offset - selection) < abs($1.offset - selection) }
            .map(\.element)
        guard !wanted.isEmpty else { return }
        let session = sessionNumber
        provider.refresh(wanted, maxPixelHeight: configuration.thumbnailPixelHeight) { [weak self] id, image in
            guard let self, self.sessionNumber == session, self.machine.phase == .visible,
                  self.items.contains(where: { $0.id == id }) else { return }
            let span = PerfSpan("switcher.thumbnail")
            self.presenter.setThumbnail(image, for: id)
            span.end()
        }
    }

    private func refreshBadges() {
        let session = sessionNumber
        badges?.refresh { [weak self] badges in
            guard let self, self.sessionNumber == session, self.machine.phase == .visible else { return }
            self.presenter.setBadges(badges)
        }
    }

    private func checkHold() {
        guard machine.isOpen else { return }
        let isDown = input.isHoldDown
        if polledHold != isDown {
            polledHold = isDown
            Log.switcher.notice("Hold \(isDown ? "down" : "up", privacy: .public), as polling says")
        }
        if !isDown { run(.holdReleased) }
    }
}
