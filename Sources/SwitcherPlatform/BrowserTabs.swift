import AppKit
import AraCore
import Combine
import SwitcherCore

/// The browsers whose tabs can be read.
public enum Browsers {
    private static let dialects: [String: BrowserScripting.Dialect] = {
        let safari = ["com.apple.Safari", "com.apple.SafariTechnologyPreview"]
        let chromium = [
            "com.google.Chrome", "com.google.Chrome.beta", "com.google.Chrome.dev", "com.google.Chrome.canary",
            "com.brave.Browser", "com.brave.Browser.beta", "com.brave.Browser.nightly",
            "com.microsoft.edgemac", "com.microsoft.edgemac.Beta", "com.microsoft.edgemac.Dev", "com.microsoft.edgemac.Canary",
            "com.vivaldi.Vivaldi", "com.operasoftware.Opera", "org.chromium.Chromium",
        ]
        return Dictionary(uniqueKeysWithValues: safari.map { ($0, .safari) } + chromium.map { ($0, .chromium) })
    }()

    static func dialect(of bundleID: String) -> BrowserScripting.Dialect? { dialects[bundleID] }

    /// The bundle identifiers of those that are installed, by name.
    @MainActor static func installed() -> [(bundleID: String, name: String)] {
        dialects.keys.compactMap { id in
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: id).map { (id, $0.deletingPathExtension().lastPathComponent) }
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

/// Whether macOS lets AraUtils ask a browser.
public enum BrowserPermission: Equatable, Sendable {
    case allowed, undecided, refused, notRunning

    /// Asks macOS. With `asking`, macOS asks the user if they have not decided, and this waits for
    /// the answer. Never call it on the main thread.
    static func determine(pid: pid_t, asking: Bool) -> BrowserPermission {
        let target = NSAppleEventDescriptor(processIdentifier: pid)
        guard let address = target.aeDesc else { return .notRunning }
        switch AEDeterminePermissionToAutomateTarget(address, typeWildCard, typeWildCard, asking) {
        case noErr: return .allowed
        case OSStatus(errAEEventNotPermitted): return .refused
        case OSStatus(errAEEventWouldRequireUserConsent): return .undecided
        default: return .notRunning
        }
    }
}

/// Reads the tabs of the browsers the user allowed, when a search asks for them. Nothing is kept,
/// and the log gets numbers only.
@MainActor
public final class BrowserTabService: BrowserTabProviding {
    /// One queue per browser, so that one that hangs does not hold up the others.
    private var queues: [pid_t: DispatchQueue] = [:]
    /// Counts loads, so that what an earlier one still finds is dropped.
    private var request = 0
    /// The browsers last reported as undecided, by bundle identifier.
    public private(set) var undecidedBrowsers: [String] = []

    public init() {}

    public func load(
        _ windows: [WindowSnapshot], deliver: @escaping @MainActor (Int32, [BrowserTab]) -> Void,
        undecided: @escaping @MainActor ([String]) -> Void
    ) {
        request += 1
        let number = request
        let browsers = Dictionary(grouping: windows) { $0.pid }.compactMap { pid, windows -> Browser? in
            guard let bundleID = windows[0].bundleID, let dialect = Browsers.dialect(of: bundleID) else { return nil }
            return Browser(pid: pid, bundleID: bundleID, name: windows[0].appName, dialect: dialect, windows: windows)
        }
        queues = queues.filter { pid, _ in browsers.contains { $0.pid == pid } }
        guard !browsers.isEmpty else { return }

        let group = DispatchGroup()
        let missing = Names()
        for browser in browsers {
            queue(for: browser.pid).async(group: group) {
                switch BrowserPermission.determine(pid: browser.pid, asking: false) {
                case .allowed: break
                case .undecided: return missing.add(browser.name, browser.bundleID)
                case .refused, .notRunning: return
                }
                let start = ProcessInfo.processInfo.systemUptime
                let tabs = browser.readTabs()
                let time = (ProcessInfo.processInfo.systemUptime - start) * 1000
                Log.switcher.info("\(browser.bundleID, privacy: .public): \(tabs.map { "\($0.count) tabs" } ?? "no answer", privacy: .public) in \(time, format: .fixed(precision: 0)) ms")
                guard let tabs else { return }
                DispatchQueue.main.async { [weak self] in
                    if self?.request == number { deliver(browser.pid, tabs) }
                }
            }
        }
        group.notify(queue: .main) { [weak self] in
            let browsers = missing.sorted
            MainActor.assumeIsolated {
                guard let self, self.request == number, !browsers.isEmpty else { return }
                self.undecidedBrowsers = browsers.map(\.bundleID)
                undecided(browsers.map(\.name))
            }
        }
    }

    public func cancelLoading() { request += 1 }

    public func open(_ tab: BrowserTab, raisesWindow: Bool) {
        guard let dialect = Browsers.dialect(of: tab.bundleID) else { return }
        queue(for: tab.pid).async {
            do {
                let found = try BrowserScripting(dialect: dialect, pid: tab.pid).select(tab, raisesWindow: raisesWindow)
                if !found { Log.switcher.info("The chosen tab is gone") }
            } catch {
                Log.switcher.error("Changing tabs failed: \(String(describing: error), privacy: .public)")
            }
        }
    }

    private func queue(for pid: pid_t) -> DispatchQueue {
        if let queue = queues[pid] { return queue }
        let queue = DispatchQueue(label: "app.arautils.browser", qos: .userInitiated)
        queues[pid] = queue
        return queue
    }

    /// Browsers gathered on several queues.
    private final class Names: @unchecked Sendable {
        private let lock = NSLock()
        private var browsers: [(name: String, bundleID: String)] = []
        func add(_ name: String, _ bundleID: String) { lock.withLock { browsers.append((name, bundleID)) } }
        var sorted: [(name: String, bundleID: String)] { lock.withLock { browsers.sorted { $0.name < $1.name } } }
    }

    struct Browser: Sendable {
        var pid: pid_t
        var bundleID: String
        var name: String
        var dialect: BrowserScripting.Dialect
        var windows: [WindowSnapshot]

        /// Nil when the browser gave no answer.
        fileprivate func readTabs() -> [BrowserTab]? {
            guard let found = try? BrowserScripting(dialect: dialect, pid: pid).windows() else { return nil }
            return tabs(from: found, frames: dialect == .chromium ? ScreenLocator.frames(of: windows.map(\.id)) : [:])
        }

        func tabs(from found: [BrowserScripting.Window], frames: [WindowID: CGRect]) -> [BrowserTab] {
            let listed: [BrowserWindowID: WindowID]
            switch dialect {
            case .safari:
                let known = Set(windows.map(\.id))
                listed = found.reduce(into: [:]) { pairs, window in
                    if case .number(let number) = window.id, let raw = UInt32(exactly: number), known.contains(WindowID(raw)) {
                        pairs[window.id] = WindowID(raw)
                    }
                }
            case .chromium:
                listed = BrowserWindowPairing.pair(
                    found.map { window in
                        let title = window.active.flatMap { window.tabs.indices.contains($0 - 1) ? window.tabs[$0 - 1].title : nil }
                        return .init(id: window.id, frame: window.frame ?? .null, title: title ?? "")
                    },
                    with: windows.map { .init(id: $0.id, frame: frames[$0.id], title: $0.title) }
                )
            }
            return found.flatMap { window in
                window.tabs.enumerated().map { index, tab in
                    BrowserTab(
                        pid: pid, browserName: name, bundleID: bundleID, browserWindow: window.id, window: listed[window.id],
                        position: index + 1, identity: tab.identity, title: tab.title, address: tab.address, isActive: window.active == index + 1
                    )
                }
            }
        }
    }
}

/// For the settings: which browsers there are, and whether their tabs may be read.
@MainActor
public final class BrowserAccess: ObservableObject {
    public struct Entry: Equatable, Identifiable, Sendable {
        public var bundleID: String
        public var name: String
        public var permission: BrowserPermission
        public var id: String { bundleID }
        public init(bundleID: String, name: String, permission: BrowserPermission) {
            self.bundleID = bundleID
            self.name = name
            self.permission = permission
        }
    }

    @Published public private(set) var entries: [Entry]
    /// macOS is asking the user.
    @Published public private(set) var isAsking = false
    private let queue = DispatchQueue(label: "app.arautils.browser-access", qos: .userInitiated)
    private var tokens: [NSObjectProtocol] = []

    public init(entries: [Entry] = []) { self.entries = entries }

    /// Looks again, without asking the user anything.
    public func refresh() {
        guard !isAsking else { return }
        check(asking: [])
    }

    /// Looks again whenever an app starts or ends.
    public func startWatching() {
        guard tokens.isEmpty else { return }
        tokens = [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification].map {
            NSWorkspace.shared.notificationCenter.addObserver(forName: $0, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
        }
    }

    public func stopWatching() {
        tokens.forEach(NSWorkspace.shared.notificationCenter.removeObserver)
        tokens = []
    }

    /// Makes macOS ask the user about these browsers, one after the other.
    /// - Parameter answered: called when the user has answered them all.
    public func allow(_ bundleIDs: [String], answered: @escaping @MainActor () -> Void = {}) {
        guard !isAsking else { return }
        isAsking = true
        check(asking: Set(bundleIDs), then: answered)
    }

    private func check(asking: Set<String>, then finished: @escaping @MainActor () -> Void = {}) {
        let browsers = Browsers.installed().map { browser in
            (browser.bundleID, browser.name, NSRunningApplication.runningApplications(withBundleIdentifier: browser.bundleID).first?.processIdentifier)
        }
        queue.async {
            let entries = browsers.map { id, name, pid in
                Entry(bundleID: id, name: name, permission: pid.map { .determine(pid: $0, asking: asking.contains(id)) } ?? .notRunning)
            }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if !asking.isEmpty { self.isAsking = false }
                if self.entries != entries { self.entries = entries }
                finished()
            }
        }
    }

    public func openSystemSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
            NSWorkspace.shared.open(url)
        }
    }
}
