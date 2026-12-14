import AppKit
import ApplicationServices
import AraCore
import SwitcherCore

/// Reads the badges of the Dock's icons through Accessibility, in the background.
@MainActor
public final class DockBadges: BadgeProviding {
    public private(set) var badges: [Int32: String] = [:]
    private var isReading = false
    private var deliver: (@MainActor ([Int32: String]) -> Void)?
    private let queue = DispatchQueue(label: "app.arautils.dock-badges", qos: .userInitiated)

    public init() {}

    public func refresh(_ deliver: @escaping @MainActor ([Int32: String]) -> Void) {
        self.deliver = deliver
        // A reading under way is recent enough for whoever asks meanwhile.
        guard !isReading else { return }
        isReading = true
        queue.async {
            let started = ProcessInfo.processInfo.systemUptime
            let found = Self.read()
            let milliseconds = (ProcessInfo.processInfo.systemUptime - started) * 1000
            Log.switcher.debug("Reading the Dock took \(milliseconds, format: .fixed(precision: 1)) ms")
            DispatchQueue.main.async { self.finish(found) }
        }
    }

    private func finish(_ found: [Int32: String]?) {
        isReading = false
        let deliver = self.deliver
        self.deliver = nil
        // No answer is not "no badges".
        guard let found else { return }
        badges = found
        deliver?(found)
    }

    /// Nil when the Dock does not answer, also if only for one of its items.
    private nonisolated static func read() -> [Int32: String]? {
        guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else { return nil }
        let app = AXUIElementCreateApplication(dock.processIdentifier)
        AXUIElementSetMessagingTimeout(app, 0.5)
        guard let lists = children(of: app) else { return nil }

        var byLocation: [String: String] = [:]
        for list in lists {
            guard let items = children(of: list) else { return nil }
            for item in items {
                var values: CFArray?
                let attributes = [kAXSubroleAttribute, "AXStatusLabel", kAXURLAttribute] as CFArray
                let result = AXUIElementCopyMultipleAttributeValues(item, attributes, AXCopyMultipleAttributeOptions(rawValue: 0), &values)
                // An icon that has just gone has no badge either.
                if result == .invalidUIElement { continue }
                guard result == .success, let list = values as? [AnyObject], list.count == 3 else { return nil }
                guard list[0] as? String == "AXApplicationDockItem", let url = list[2] as? URL,
                      let label = (list[1] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !label.isEmpty
                else { continue }
                byLocation[location(url)] = label
            }
        }
        guard !byLocation.isEmpty else { return [:] }
        var apps: [String: [Int32]] = [:]
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            if let url = app.bundleURL { apps[location(url), default: []].append(app.processIdentifier) }
        }
        var badges: [Int32: String] = [:]
        for (location, badge) in byLocation {
            // With two running copies of an app it cannot be told whose badge it is.
            if let running = apps[location], running.count == 1 { badges[running[0]] = badge }
        }
        return badges
    }

    private nonisolated static func location(_ url: URL) -> String { url.resolvingSymlinksInPath().standardizedFileURL.path }

    private nonisolated static func children(of element: AXUIElement) -> [AXUIElement]? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &value) == .success else { return nil }
        return value as? [AXUIElement]
    }
}
