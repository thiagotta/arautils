import ApplicationServices
import Foundation
import AraCore
import AraPlatform
import SwitcherCore

/// Accessibility elements are thread-safe CoreFoundation objects; this lets them cross actors.
struct AXElement: @unchecked Sendable {
    let ref: AXUIElement
}

/// What one pass over an app's accessibility tree produced.
struct ScanOutput: @unchecked Sendable {
    /// The app's windows, or nil when the app did not answer.
    var windows: [WindowFacts]?
    var elements: [WindowID: AXElement] = [:]
    /// The window the app reports as focused, if it answered and has one.
    var focused: WindowID?
    /// A newly created observer, when one was requested and could be set up.
    var observer: AXObserver?
    /// Where every window was at the time of the scan; nil when the WindowServer did not say.
    var sample: SpaceService.Sample?
    /// Windows on other Spaces that exist but gave no description.
    var undescribed: [WindowID: [SpaceID]] = [:]
    /// Part of the answer is missing for a passing reason; scanning again soon should complete it.
    var isIncomplete = false
    /// Whether everything was asked and answered, so that no windows means no windows.
    var isComplete = false
    /// Windows among `undescribed` for which no element was found, and where to resume looking.
    var elementsMissing: Set<WindowID> = []
    var nextElementID: UInt64 = 0
}

/// What a scan needs to know beforehand.
struct ScanRequest: Sendable {
    var pid: pid_t
    var isHidden: Bool
    var installObserver: Bool
    /// System uptime when the scan was requested; older information about Spaces is not used.
    var time: TimeInterval
    /// Elements of windows seen before, including ones too minor to list, so that those are not
    /// searched for again. They stay valid when the Space changes.
    var known: [WindowID: AXElement] = [:]
    /// Windows whose element could not be found after several attempts.
    var givenUp: Set<WindowID> = []
    var firstElementID: UInt64 = 0
}

/// Blocking Accessibility reads. Everything here talks to another process and must run off the
/// main thread.
enum AXScanner {
    static let observedNotifications: [String] = [
        kAXWindowCreatedNotification,
        kAXUIElementDestroyedNotification,
        kAXFocusedWindowChangedNotification,
        kAXMainWindowChangedNotification,
        kAXTitleChangedNotification,
        kAXWindowMiniaturizedNotification,
        kAXWindowDeminiaturizedNotification,
    ]

    private static let windowAttributes: [String] = [
        kAXRoleAttribute, kAXSubroleAttribute, kAXTitleAttribute, kAXMinimizedAttribute, kAXSizeAttribute,
        "AXFullScreen",
    ]

    static func scan(_ request: ScanRequest, callback: AXObserverCallback) -> ScanOutput {
        let pid = request.pid
        var output = ScanOutput()
        let app = AXUIElementCreateApplication(pid)

        var value: CFTypeRef?
        switch AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value) {
        case .success:
            var facts: [WindowFacts] = []
            output.isComplete = true
            for element in (value as? [AXUIElement]) ?? [] {
                guard let id = windowID(of: element), let window = self.facts(for: element, id: id, pid: pid) else {
                    // Anything that may be a window; apps also list things that certainly are none.
                    if (string(element, kAXRoleAttribute) ?? kAXWindowRole) == kAXWindowRole { output.isComplete = false }
                    continue
                }
                facts.append(window)
                output.elements[id] = AXElement(ref: element)
            }
            output.windows = facts
        case .noValue, .attributeUnsupported:
            output.windows = []
            output.isComplete = true
        default:
            // Busy, not ready yet, or refusing: this is "no answer", never "no windows".
            return output
        }

        output.focused = element(app, kAXFocusedWindowAttribute).flatMap(windowID)

        if request.installObserver {
            output.observer = makeObserver(pid: pid, app: app, callback: callback)
        }
        addWindowsElsewhere(to: &output, app: app, request: request)
        return output
    }

    // MARK: Other Spaces

    /// Adds the windows the app did not list because they are on Spaces that are not showing.
    private static func addWindowsElsewhere(to output: inout ScanOutput, app: AXUIElement, request: ScanRequest) {
        guard var windows = output.windows else { return }
        guard let sample = SpaceService.census(notBefore: request.time) else {
            // No answer is not "no windows elsewhere": keep everything the app did not mention.
            output.isComplete = false
            if SpaceService.isSupported {
                for id in request.known.keys where output.elements[id] == nil { output.undescribed[id] = [] }
                output.isIncomplete = true
            }
            return
        }
        output.sample = sample
        let census = sample.census
        let tabs = WindowReconciler.tabsBehind(windows, census: census, appIsHidden: request.isHidden)
        windows.removeAll { tabs.contains($0.id) }
        tabs.forEach { output.elements[$0] = nil }
        for index in windows.indices {
            windows[index].spaces = census.windows[windows[index].id]?.spaces ?? []
        }

        if request.isHidden, WindowReconciler.mayHideMore(
            pid: request.pid, listed: Set(output.elements.keys), known: Set(request.known.keys), census: census
        ) { output.isComplete = false }

        let wanted = WindowReconciler.lookups(
            pid: request.pid, listed: Set(output.elements.keys), known: Set(request.known.keys), census: census
        )
        var elements = request.known.filter { wanted.contains($0.key) }
        var missing = Set(wanted).subtracting(elements.keys)
        if !missing.isEmpty {
            // Unlike the window list, these two are not limited to the Spaces that are showing.
            for attribute in [kAXFocusedWindowAttribute, kAXMainWindowAttribute] {
                if let element = element(app, attribute), let id = windowID(of: element), missing.remove(id) != nil {
                    elements[id] = AXElement(ref: element)
                }
            }
        }
        let searchable = missing.subtracting(request.givenUp)
        if !searchable.isEmpty {
            let search = findElements(pid: request.pid, windows: searchable, from: request.firstElementID)
            elements.merge(search.found) { _, new in new }
            missing.subtract(search.found.keys)
            output.nextElementID = search.next
        }
        output.elementsMissing = missing

        for id in wanted {
            guard let entry = census.windows[id] else { continue }
            let verdict = WindowReconciler.verdict(
                facts: elements[id].flatMap { facts(for: $0.ref, id: id, pid: request.pid) }, entry: entry,
                isElsewhere: census.layout.otherSpace(for: entry.spaces) != nil, appIsHidden: request.isHidden
            )
            switch verdict {
            case .list(var facts):
                facts.spaces = entry.spaces
                windows.append(facts)
                output.elements[id] = elements[id]
            case .keepIfKnown:
                output.undescribed[id] = entry.spaces
                if elements[id] != nil { output.isIncomplete = true }
            case .drop:
                output.elementsMissing.remove(id)
            }
        }
        output.windows = windows
    }

    /// Looks for windows by trying the app's element ids in turn, for a tenth of a second at most.
    ///
    /// An app numbers its accessibility elements as they are first asked for, so windows usually
    /// have low numbers. The token layout comes from the MIT-licensed yabai window manager.
    private static func findElements(
        pid: pid_t, windows: Set<WindowID>, from first: UInt64
    ) -> (found: [WindowID: AXElement], next: UInt64) {
        guard let create = PrivateSymbols.axCreateWithToken else { return ([:], first) }
        var token = Data(count: 20)
        token.withUnsafeMutableBytes { bytes in
            bytes.storeBytes(of: pid, toByteOffset: 0, as: pid_t.self)
            bytes.storeBytes(of: 0x636F_636F, toByteOffset: 8, as: UInt32.self) // "coco"
        }
        var found: [WindowID: AXElement] = [:]
        var id = first
        let deadline = ProcessInfo.processInfo.systemUptime + 0.1
        while found.count < windows.count, ProcessInfo.processInfo.systemUptime < deadline {
            token.withUnsafeMutableBytes { $0.storeBytes(of: id, toByteOffset: 12, as: UInt64.self) }
            id += 1
            // Every element inside a window also reports that window's id, hence the role check.
            guard let element = create(token as CFData)?.takeRetainedValue(),
                  string(element, kAXRoleAttribute) == kAXWindowRole,
                  let window = windowID(of: element), windows.contains(window)
            else { continue }
            found[window] = AXElement(ref: element)
        }
        return (found, id)
    }

    /// The window an app reports as focused. Blocks on the app.
    static func focusedWindow(pid: pid_t) -> WindowID? {
        element(AXUIElementCreateApplication(pid), kAXFocusedWindowAttribute).flatMap(windowID)
    }

    private static func element(_ owner: AXUIElement, _ attribute: String) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(owner, attribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID()
        else { return nil }
        return (value as! AXUIElement)
    }

    private static func string(_ owner: AXUIElement, _ attribute: String) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(owner, attribute as CFString, &value) == .success else { return nil }
        return value as? String
    }

    static func windowID(of element: AXUIElement) -> WindowID? {
        guard let getWindow = PrivateSymbols.axGetWindow else { return nil }
        var id: CGWindowID = 0
        guard getWindow(element, &id) == .success, id != 0 else { return nil }
        return WindowID(id)
    }

    private static func facts(for element: AXUIElement, id: WindowID, pid: pid_t) -> WindowFacts? {
        var values: CFArray?
        let options = AXCopyMultipleAttributeOptions(rawValue: 0)
        guard AXUIElementCopyMultipleAttributeValues(element, windowAttributes as CFArray, options, &values) == .success,
              let list = values as? [AnyObject], list.count == 6
        else { return nil }
        guard let role = list[0] as? String else { return nil }
        var size = CGSize.zero
        if CFGetTypeID(list[4]) == AXValueGetTypeID() {
            AXValueGetValue(list[4] as! AXValue, .cgSize, &size)
        }
        return WindowFacts(
            id: id, pid: pid, role: role, subrole: list[1] as? String, title: (list[2] as? String) ?? "",
            size: size, isMinimized: (list[3] as? Bool) ?? false, isFullscreen: (list[5] as? Bool) ?? false
        )
    }

    /// Creates an observer for the app and attaches it to the main run loop. Returns nil when the
    /// app is not ready to be observed yet; the caller retries on a later scan.
    private static func makeObserver(pid: pid_t, app: AXUIElement, callback: AXObserverCallback) -> AXObserver? {
        var created: AXObserver?
        guard AXObserverCreate(pid, callback, &created) == .success, let observer = created else { return nil }
        let context = UnsafeMutableRawPointer(bitPattern: Int(pid))
        for name in observedNotifications {
            let error = AXObserverAddNotification(observer, app, name as CFString, context)
            switch error {
            case .success, .notificationAlreadyRegistered, .notificationUnsupported:
                continue
            default:
                Log.windows.debug("pid \(pid): cannot observe \(name, privacy: .public) (\(error.rawValue))")
                return nil
            }
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        return observer
    }
}
