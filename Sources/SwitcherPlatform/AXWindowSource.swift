import AppKit
import ApplicationServices
import AraCore
import AraPlatform
import SwitcherCore

/// Keeps a `WindowCatalog` current using the Accessibility API and workspace notifications.
///
/// Per regular app there is one accessibility observer. Structural notifications trigger a
/// debounced re-scan of that app off the main thread; the result replaces the app's entries.
/// A scan that gets no answer changes nothing and is retried.
///
/// Apps only list their windows on the Spaces that are showing. Each scan fills in the rest from
/// the WindowServer (see `AXScanner`), and everything is re-scanned when the Space changes.
@MainActor
public final class AXWindowSource: CatalogProviding {
    public private(set) var catalog = WindowCatalog()
    /// Called on the main actor whenever the catalog's contents or focus may have changed.
    public var onChange: (@MainActor () -> Void)?
    /// Called when an app starts being tracked, for example to warm its icon.
    public var onAppTracked: (@MainActor (NSRunningApplication) -> Void)?

    @MainActor private final class TrackedApp {
        let application: NSRunningApplication
        var observer: AXObserver?
        let scanTimer = EarliestTimer(scheduler: MainScheduler())
        var scanInFlight = false
        var rescanWanted = false
        var retryIndex = 0
        /// Attempts to find the elements of windows on other Spaces, and where to resume.
        var searches: [WindowID: Int] = [:]
        var nextElementID: UInt64 = 0
        init(_ application: NSRunningApplication) { self.application = application }
    }

    private static weak var current: AXWindowSource?
    private static let maximumSearches = 3
    private static let retryDelays: [TimeInterval] = [0.2, 1, 2, 5]

    private var apps: [pid_t: TrackedApp] = [:]
    private var elements: [WindowID: AXElement] = [:]
    private var elementOwner: [WindowID: pid_t] = [:]
    private var frontmostPID: pid_t?
    private static let ownPID = ProcessInfo.processInfo.processIdentifier
    private var ownWindows: [WindowFacts] = []
    private var ownFocus: WindowID?
    private var tokens: [NSObjectProtocol] = []
    private var systemTokens: [(NotificationCenter, NSObjectProtocol)] = []
    /// When the Space layout now in the catalog was read.
    private var layoutTime: TimeInterval = 0
    private var runningAppsObservation: NSKeyValueObservation?
    private var lastRefresh: TimeInterval = 0
    private var started = false

    private let scanQueue: OperationQueue = {
        let queue = OperationQueue()
        queue.name = "app.arautils.ax-scan"
        queue.maxConcurrentOperationCount = 6
        queue.qualityOfService = .userInitiated
        return queue
    }()

    public init() {}

    // MARK: CatalogProviding

    public var orderedWindows: [WindowSnapshot] { catalog.ordered }
    public var focusedWindow: WindowID? { catalog.focusedWindow }
    public var frontmostApp: Int32? { frontmostPID }
    public var appsWithoutWindows: [WindowSnapshot] { catalog.appsWithoutWindows }
    public func isRunning(_ pid: Int32) -> Bool { catalog.isRunning(pid) }

    public func requestRefresh() {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastRefresh > 1 else { return }
        lastRefresh = now
        syncApps()
        for pid in apps.keys { scheduleScan(pid, after: 0) }
    }

    /// Looks at one app again soon, for example after acting on one of its windows.
    public func rescan(_ pid: pid_t) {
        scheduleScan(pid, after: 0)
    }

    /// Re-verifies everything now, whatever was tried before.
    private func resync(_ reason: String, startOver: Bool) {
        guard started else { return }
        Log.windows.info("Re-verifying all windows: \(reason, privacy: .public)")
        for tracked in apps.values {
            tracked.retryIndex = 0
            if startOver { tracked.searches.removeAll() }
        }
        lastRefresh = 0
        requestRefresh()
    }

    // MARK: Own windows

    /// Lists the windows of this app, which AppKit knows. Asking Accessibility about oneself would
    /// run AppKit off the main thread.
    /// - Parameter windows: the one used last first.
    public func setOwnWindows(_ windows: [WindowFacts], focused: WindowID?) {
        let isNew = ownWindows.isEmpty && !windows.isEmpty
        ownWindows = windows
        ownFocus = focused
        guard started else { return }
        if isNew { onAppTracked?(.current) }
        if applyOwnWindows() { onChange?() }
    }

    private func applyOwnWindows() -> Bool {
        guard !ownWindows.isEmpty else { return catalog.apply(.appRemoved(pid: Self.ownPID)) }
        var changed = catalog.apply(.appUpdated(Self.facts(for: .current)))
        changed = catalog.apply(.appScanned(pid: Self.ownPID, .answered(ownWindows))) || changed
        if let ownFocus, frontmostPID == Self.ownPID { changed = catalog.apply(.windowFocused(ownFocus)) || changed }
        return changed
    }

    private func observeSystem() {
        func observe(_ center: NotificationCenter, _ name: Notification.Name, _ reason: String, startOver: Bool = false) {
            systemTokens.append((center, center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.resync(reason, startOver: startOver)
                    // After waking, apps can take a while before they answer properly.
                    guard startOver else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self?.resync(reason, startOver: false) }
                }
            }))
        }
        let workspace = NSWorkspace.shared.notificationCenter
        observe(workspace, NSWorkspace.activeSpaceDidChangeNotification, "Space changed")
        observe(workspace, NSWorkspace.didWakeNotification, "woke up", startOver: true)
        observe(workspace, NSWorkspace.sessionDidBecomeActiveNotification, "session active", startOver: true)
        observe(.default, NSApplication.didChangeScreenParametersNotification, "displays changed")
        observe(DistributedNotificationCenter.default(), Notification.Name("com.apple.screenIsUnlocked"), "unlocked", startOver: true)
    }

    // MARK: Lifecycle

    public func start() {
        guard !started else { return }
        started = true
        Self.current = self
        // The default of six seconds would stall a scan queue behind one hung app.
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1.0)

        catalog.apply(.seedOrder(Self.onScreenWindowOrder()))
        frontmostPID = NSWorkspace.shared.frontmostApplication?.processIdentifier
        if let frontmostPID { catalog.apply(.appActivated(pid: frontmostPID)) }

        let center = NSWorkspace.shared.notificationCenter
        func observe(_ name: Notification.Name, _ handler: @escaping @MainActor (AXWindowSource, NSRunningApplication) -> Void) {
            tokens.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
                let application = app
                MainActor.assumeIsolated {
                    guard let self else { return }
                    handler(self, application)
                }
            })
        }
        observe(NSWorkspace.didActivateApplicationNotification) { $0.appActivated($1) }
        observe(NSWorkspace.didHideApplicationNotification) { $0.appVisibilityChanged($1) }
        observe(NSWorkspace.didUnhideApplicationNotification) { $0.appVisibilityChanged($1) }
        observe(NSWorkspace.didLaunchApplicationNotification) { source, _ in source.syncApps() }
        observe(NSWorkspace.didTerminateApplicationNotification) { source, _ in source.syncApps() }
        // Launch and terminate notifications miss some apps; the running list does not.
        runningAppsObservation = NSWorkspace.shared.observe(\.runningApplications) { [weak self] _, _ in
            DispatchQueue.main.async { self?.syncApps() }
        }
        observeSystem()
        syncApps()
        if !ownWindows.isEmpty { onAppTracked?(.current) }
        _ = applyOwnWindows()
    }

    public func stop() {
        guard started else { return }
        started = false
        for token in tokens { NSWorkspace.shared.notificationCenter.removeObserver(token) }
        tokens.removeAll()
        for (center, token) in systemTokens { center.removeObserver(token) }
        systemTokens.removeAll()
        layoutTime = 0
        runningAppsObservation = nil
        for pid in Array(apps.keys) { untrack(pid) }
        catalog = WindowCatalog()
        elements.removeAll()
        elementOwner.removeAll()
        if Self.current === self { Self.current = nil }
    }

    /// The accessibility element for a listed window, used to act on it.
    public func element(for id: WindowID) -> AXUIElement? { elements[id]?.ref }

    // MARK: Apps

    private func syncApps() {
        guard started else { return }
        var alive = Set<pid_t>()
        for application in NSWorkspace.shared.runningApplications {
            let pid = application.processIdentifier
            guard pid > 0, pid != Self.ownPID, !application.isTerminated, application.activationPolicy == .regular else { continue }
            alive.insert(pid)
            if apps[pid] == nil { track(application) }
        }
        for pid in apps.keys where !alive.contains(pid) { untrack(pid) }
    }

    private func track(_ application: NSRunningApplication) {
        let pid = application.processIdentifier
        apps[pid] = TrackedApp(application)
        catalog.apply(.appUpdated(Self.facts(for: application)))
        onAppTracked?(application)
        scheduleScan(pid, after: 0)
    }

    private func untrack(_ pid: pid_t) {
        guard let tracked = apps.removeValue(forKey: pid) else { return }
        tracked.scanTimer.cancel()
        if let observer = tracked.observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        }
        for (id, owner) in elementOwner where owner == pid {
            elements.removeValue(forKey: id)
            elementOwner.removeValue(forKey: id)
        }
        if catalog.apply(.appRemoved(pid: pid)) { onChange?() }
    }

    private func appActivated(_ application: NSRunningApplication) {
        let pid = application.processIdentifier
        frontmostPID = pid
        // Until the newly active app names its focused window, no listed window has focus.
        var changed = catalog.apply(.focusLeftCatalog)
        changed = catalog.apply(.appActivated(pid: pid)) || changed
        if pid == Self.ownPID { changed = applyOwnWindows() || changed }
        syncApps()
        scheduleScan(pid, after: 0)
        if changed { onChange?() }
    }

    private func appVisibilityChanged(_ application: NSRunningApplication) {
        if application.processIdentifier == Self.ownPID, applyOwnWindows() { onChange?() }
        guard apps[application.processIdentifier] != nil else { return }
        if catalog.apply(.appUpdated(Self.facts(for: application))) { onChange?() }
        // Windows that were never seen before can only be told from closed ones once visible.
        scheduleScan(application.processIdentifier, after: 0.05)
    }

    private static func facts(for application: NSRunningApplication) -> AppFacts {
        AppFacts(
            pid: application.processIdentifier, name: application.localizedName ?? "App",
            bundleID: application.bundleIdentifier, isHidden: application.isHidden
        )
    }

    // MARK: Scanning

    private func scheduleScan(_ pid: pid_t, after delay: TimeInterval) {
        guard let tracked = apps[pid] else { return }
        if tracked.scanInFlight {
            tracked.rescanWanted = true
            return
        }
        tracked.scanTimer.schedule(after: delay) { [weak self] in self?.startScan(pid) }
    }

    private func startScan(_ pid: pid_t) {
        guard let tracked = apps[pid] else { return }
        tracked.scanInFlight = true
        let request = ScanRequest(
            pid: pid, isHidden: tracked.application.isHidden, installObserver: tracked.observer == nil,
            time: ProcessInfo.processInfo.systemUptime, known: elements.filter { elementOwner[$0.key] == pid },
            givenUp: Set(tracked.searches.filter { $0.value >= Self.maximumSearches }.keys),
            firstElementID: tracked.nextElementID
        )
        scanQueue.addOperation {
            let output = AXScanner.scan(request, callback: accessibilityCallback)
            DispatchQueue.main.async {
                AXWindowSource.current?.finishScan(pid, output)
            }
        }
    }

    private func finishScan(_ pid: pid_t, _ output: ScanOutput) {
        guard let tracked = apps[pid] else {
            // The app quit while it was being scanned; drop the observer we may have attached.
            if let observer = output.observer {
                CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
            }
            return
        }
        tracked.scanInFlight = false
        if let observer = output.observer { tracked.observer = observer }

        var changed = false
        if let windows = output.windows {
            for (id, owner) in elementOwner where owner == pid && output.undescribed[id] == nil {
                elements.removeValue(forKey: id)
                elementOwner.removeValue(forKey: id)
            }
            for (id, element) in output.elements {
                elements[id] = element
                elementOwner[id] = pid
            }
            // Scans finish out of order; never go back to an older layout.
            if let sample = output.sample, sample.time > layoutTime {
                layoutTime = sample.time
                changed = catalog.apply(.spacesChanged(sample.census.layout))
            }
            changed = catalog.apply(.appScanned(pid: pid, .answered(windows, undescribed: output.undescribed, isComplete: output.isComplete))) || changed
            noteSearch(tracked, pid, output)
            if pid == frontmostPID, let focused = output.focused, catalog.contains(focused) {
                changed = catalog.apply(.windowFocused(focused)) || changed
            }
            if tracked.observer == nil || output.isIncomplete {
                retry(tracked, pid)
            } else {
                tracked.retryIndex = 0
            }
        } else {
            retry(tracked, pid)
        }

        if tracked.rescanWanted {
            tracked.rescanWanted = false
            scheduleScan(pid, after: 0.05)
        }
        if changed { onChange?() }
    }

    /// Continues looking for windows on other Spaces a little later, a limited number of times.
    private func noteSearch(_ tracked: TrackedApp, _ pid: pid_t, _ output: ScanOutput) {
        let missing = output.elementsMissing
        tracked.searches = tracked.searches.filter { missing.contains($0.key) }
        if missing.contains(where: { tracked.searches[$0] == nil }) {
            // A newcomer may have any element id, so its search starts over.
            tracked.nextElementID = 0
        } else {
            tracked.nextElementID = output.nextElementID
        }
        for id in missing { tracked.searches[id, default: 0] += 1 }
        if tracked.searches.values.contains(where: { $0 < Self.maximumSearches }) {
            scheduleScan(pid, after: 1)
        }
    }

    private func retry(_ tracked: TrackedApp, _ pid: pid_t) {
        guard tracked.retryIndex < Self.retryDelays.count else { return }
        let delay = Self.retryDelays[tracked.retryIndex]
        tracked.retryIndex += 1
        scheduleScan(pid, after: delay)
    }

    // MARK: Accessibility notifications

    fileprivate func received(_ notification: String, element: AXElement, pid: pid_t) {
        guard apps[pid] != nil else { return }
        switch notification {
        case kAXFocusedWindowChangedNotification, kAXMainWindowChangedNotification:
            // Reading the window id may talk to the app, so it happens off the main thread.
            scanQueue.addOperation {
                let id = AXScanner.windowID(of: element.ref)
                DispatchQueue.main.async { AXWindowSource.current?.windowReportedFocused(id, pid: pid) }
            }
            scheduleScan(pid, after: 0.05)
        case kAXTitleChangedNotification:
            // Some apps retitle constantly (terminals, browsers); this is the least urgent update.
            scheduleScan(pid, after: 0.3)
        case kAXUIElementDestroyedNotification:
            // Fires for every kind of element; only a known window matters.
            let isKnownWindow = elementOwner.contains { id, owner in
                owner == pid && elements[id].map { CFEqual($0.ref, element.ref) } == true
            }
            if isKnownWindow { scheduleScan(pid, after: 0.05) }
        default:
            scheduleScan(pid, after: 0.05)
        }
    }

    private func windowReportedFocused(_ id: WindowID?, pid: pid_t) {
        // Only the frontmost app's report means the user is in that window.
        guard let id, pid == frontmostPID else { return }
        if catalog.apply(.windowFocused(id)) { onChange?() }
    }

    fileprivate static func deliver(_ notification: String, element: AXElement, pid: pid_t) {
        current?.received(notification, element: element, pid: pid)
    }

    // MARK: Initial order

    /// Window ids currently on screen, front to back. Needs no permission.
    private static func onScreenWindowOrder() -> [WindowID] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else { return [] }
        return list.compactMap { info in
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                  let number = info[kCGWindowNumber as String] as? UInt32
            else { return nil }
            return WindowID(number)
        }
    }
}

/// Observers are attached to the main run loop, so this runs on the main thread.
private func accessibilityCallback(
    _ observer: AXObserver, _ element: AXUIElement, _ notification: CFString, _ context: UnsafeMutableRawPointer?
) {
    let pid = pid_t(Int(bitPattern: context))
    let name = notification as String
    let wrapped = AXElement(ref: element)
    MainActor.assumeIsolated {
        AXWindowSource.deliver(name, element: wrapped, pid: pid)
    }
}
