import AppKit
import ApplicationServices
import AraCore
import Combine

/// The privacy permissions AraUtils depends on, kept current while the app runs.
@MainActor
public final class Permissions: ObservableObject {
    /// Accessibility: required to list windows, focus them, and notice the hold key being released.
    @Published public private(set) var accessibilityGranted: Bool

    public enum ScreenRecording: Equatable, Sendable {
        case missing
        /// Allowed while this process was running; macOS applies it from the next start.
        case allowedAfterRestart
        case allowed
    }

    /// Screen Recording: needed for screenshots and for window pictures; the switcher works without it.
    @Published public private(set) var screenRecording: ScreenRecording
    private var askedForScreenRecording = false
    private var screenRecordingTimer: Timer?

    private var pollTimer: Timer?
    private var observer: NSObjectProtocol?

    public init() {
        accessibilityGranted = AXIsProcessTrusted()
        screenRecording = CGPreflightScreenCaptureAccess() ? .allowed : .missing
    }

    /// A fixed state, for snapshots.
    public init(accessibility: Bool = true, screenRecording: ScreenRecording) {
        accessibilityGranted = accessibility
        self.screenRecording = screenRecording
    }

    // MARK: Screen Recording

    /// The first call shows the system's own prompt, whose button leads to System Settings. macOS
    /// adds the app to the Screen Recording list only through that prompt, so nothing may open on
    /// top of it. Later calls open the pane. Never called unless the user asks.
    public func requestScreenRecording() {
        guard screenRecording == .missing else { return }
        if askedForScreenRecording {
            openSettings(pane: "Privacy_ScreenCapture")
            return
        }
        askedForScreenRecording = true
        Task {
            // Already allowed since we started? Then clearing the entry would undo that.
            await refreshScreenRecording()
            guard screenRecording == .missing else { return }
            await Self.forgetOwnEntry(service: "ScreenCapture")
            _ = CGRequestScreenCaptureAccess()
        }
    }

    /// Follows Screen Recording while someone is looking at its status. macOS never updates the
    /// answer inside a running process, so this asks a short-lived copy of AraUtils instead.
    public func setWatchingScreenRecording(_ watching: Bool) {
        screenRecordingTimer?.invalidate()
        screenRecordingTimer = nil
        guard watching, screenRecording == .missing else { return }
        screenRecordingTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                Task { await self.refreshScreenRecording() }
            }
        }
    }

    private func refreshScreenRecording() async {
        guard screenRecording == .missing, let executable = Bundle.main.executableURL else { return }
        guard await Self.run(executable, [Self.screenRecordingStatusFlag]) == 0 else { return }
        Log.app.info("Screen Recording was allowed; it applies from the next start")
        screenRecording = .allowedAfterRestart
        setWatchingScreenRecording(false)
    }

    /// Makes the executable report Screen Recording through its exit code: 0 when allowed.
    public static let screenRecordingStatusFlag = "--screen-recording-status"
    public nonisolated static func screenRecordingStatusExitCode() -> Int32 {
        CGPreflightScreenCaptureAccess() ? 0 : 1
    }

    /// Starts tracking changes. The system posts a distributed notification when any app's
    /// Accessibility trust changes; while permission is missing we also poll once a second, since
    /// that is exactly when the user is likely to be granting it.
    public func startMonitoring() {
        guard observer == nil else { return }
        observer = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.accessibility.api"), object: nil, queue: .main
        ) { [weak self] _ in
            // The trust database is updated slightly after the notification is posted.
            MainActor.assumeIsolated {
                for delay in [0.2, 1.0, 3.0] {
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay) { self?.refresh() }
                }
            }
        }
        updatePolling()
    }

    public func refresh() {
        let granted = AXIsProcessTrusted()
        if granted != accessibilityGranted {
            Log.app.info("Accessibility permission is now \(granted ? "granted" : "missing", privacy: .public)")
            accessibilityGranted = granted
        }
        updatePolling()
    }

    /// Shows the system's own prompt, which adds AraUtils to the Accessibility list.
    ///
    /// An entry left by a build with another signature looks switched on in System Settings but
    /// does not apply, and hides the problem. Since the permission is missing right now, whatever
    /// entry exists is of no use, so it is cleared first and the prompt starts from scratch.
    public func requestAccessibility() {
        refresh()
        guard !accessibilityGranted else { return }
        Task {
            await Self.forgetOwnEntry(service: "Accessibility")
            let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
        }
    }

    private func openSettings(pane: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Removes AraUtils' own entry for one permission; other apps are not affected.
    private static func forgetOwnEntry(service: String) async {
        guard let bundleID = Bundle.main.bundleIdentifier else { return }
        let status = await run(URL(fileURLWithPath: "/usr/bin/tccutil"), ["reset", service, bundleID])
        Log.app.info("Cleared the \(service, privacy: .public) entry (\(status))")
    }

    /// Runs a program without blocking the main thread. Returns -1 when it cannot be started.
    private static func run(_ executable: URL, _ arguments: [String]) async -> Int32 {
        await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = executable
            process.arguments = arguments
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            process.terminationHandler = { continuation.resume(returning: $0.terminationStatus) }
            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                continuation.resume(returning: -1)
            }
        }
    }

    private func updatePolling() {
        if accessibilityGranted {
            pollTimer?.invalidate()
            pollTimer = nil
        } else if pollTimer == nil, observer != nil {
            pollTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
        }
    }
}
