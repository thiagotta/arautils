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
@MainActor
public final class AXWindowSource: CatalogProviding {
    public private(set) var catalog = WindowCatalog()
    /// Called on the main actor whenever the catalog's contents or focus may have changed.
    public var onChange: (@MainActor () -> Void)?
    /// Called when an app starts being tracked, for example to warm its icon.
    public var onAppTracked: (@MainActor (NSRunningApplication) -> Void)?

    private final class TrackedApp {
        let application: NSRunningApplication
        var observer: AXObserver?
        var pendingScan: Task<Void, Never>?
        var scanInFlight = false
        var rescanWanted = false
        var retryIndex = 0
        init(_ application: NSRunningApplication) { self.application = application }
    }

    private static weak var current: AXWindowSource?
    private static let retryDelays: [Duration] = [.milliseconds(200), .seconds(1), .seconds(2), .seconds(5)]

    private var apps: [pid_t: TrackedApp] = [:]
    private var elements: [WindowID: AXElement] = [:]
    private var elementOwner: [WindowID: pid_t] = [:]
    private var frontmostPID: pid_t?
    private var tokens: [NSObjectProtocol] = []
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

    public func requestRefresh() {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastRefresh > 1 else { return }
        lastRefresh = now
        syncApps()
        for pid in apps.keys { scheduleScan(pid, after: .zero) }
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

        let center = NSWorkspace.shared.notificationCenter
        func observe(_ name: Notification.Name, _ handler: @escaping @MainActor (AXWindowSource, NSRunningApplication) -> Void) {
            tokens.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
                nonisolated(unsafe) let application = app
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
        syncApps()
    }

    public func stop() {
        guard started else { return }
        started = false
        for token in tokens { NSWorkspace.shared.notificationCenter.removeObserver(token) }
        tokens.removeAll()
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
        let ownPID = ProcessInfo.processInfo.processIdentifier
        var alive = Set<pid_t>()
        for application in NSWorkspace.shared.runningApplications {
            let pid = application.processIdentifier
            guard pid > 0, pid != ownPID, !application.isTerminated, application.activationPolicy == .regular else { continue }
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
        scheduleScan(pid, after: .zero)
    }

    private func untrack(_ pid: pid_t) {
        guard let tracked = apps.removeValue(forKey: pid) else { return }
        tracked.pendingScan?.cancel()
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
        let changed = catalog.apply(.focusLeftCatalog)
        syncApps()
        scheduleScan(pid, after: .zero)
        if changed { onChange?() }
    }

    private func appVisibilityChanged(_ application: NSRunningApplication) {
        guard apps[application.processIdentifier] != nil else { return }
        if catalog.apply(.appUpdated(Self.facts(for: application))) { onChange?() }
    }

    private static func facts(for application: NSRunningApplication) -> AppFacts {
        AppFacts(
            pid: application.processIdentifier, name: application.localizedName ?? "App",
            bundleID: application.bundleIdentifier, isHidden: application.isHidden
        )
    }

    // MARK: Scanning

    private func scheduleScan(_ pid: pid_t, after delay: Duration) {
        guard let tracked = apps[pid] else { return }
        if tracked.scanInFlight {
            tracked.rescanWanted = true
            return
        }
        guard tracked.pendingScan == nil else { return } // an earlier request is already waiting
        tracked.pendingScan = Task { [weak self] in
            if delay > .zero { try? await Task.sleep(for: delay) }
            guard !Task.isCancelled else { return }
            self?.startScan(pid)
        }
    }

    private func startScan(_ pid: pid_t) {
        guard let tracked = apps[pid] else { return }
        tracked.pendingScan = nil
        tracked.scanInFlight = true
        let needsObserver = tracked.observer == nil
        scanQueue.addOperation {
            let output = AXScanner.scan(pid: pid, installObserver: needsObserver, callback: accessibilityCallback)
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
            tracked.retryIndex = 0
            for (id, owner) in elementOwner where owner == pid {
                elements.removeValue(forKey: id)
                elementOwner.removeValue(forKey: id)
            }
            for (id, element) in output.elements {
                elements[id] = element
                elementOwner[id] = pid
            }
            changed = catalog.apply(.appScanned(pid: pid, .answered(windows)))
            if pid == frontmostPID, let focused = output.focused, catalog.contains(focused) {
                changed = catalog.apply(.windowFocused(focused)) || changed
            }
            if tracked.observer == nil { retry(tracked, pid) }
        } else {
            retry(tracked, pid)
        }

        if tracked.rescanWanted {
            tracked.rescanWanted = false
            scheduleScan(pid, after: .milliseconds(50))
        }
        if changed { onChange?() }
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
            scheduleScan(pid, after: .milliseconds(50))
        case kAXTitleChangedNotification:
            // Some apps retitle constantly (terminals, browsers); this is the least urgent update.
            scheduleScan(pid, after: .milliseconds(300))
        case kAXUIElementDestroyedNotification:
            // Fires for every kind of element; only a known window matters.
            let isKnownWindow = elementOwner.contains { id, owner in
                owner == pid && elements[id].map { CFEqual($0.ref, element.ref) } == true
            }
            if isKnownWindow { scheduleScan(pid, after: .milliseconds(50)) }
        default:
            scheduleScan(pid, after: .milliseconds(50))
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
