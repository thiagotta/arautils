import AppKit
import ApplicationServices
import AraCore
import Combine

/// The privacy permissions arautils depends on, kept current while the app runs.
@MainActor
public final class Permissions: ObservableObject {
    /// Accessibility: required to list windows, focus them, and notice the hold key being released.
    @Published public private(set) var accessibilityGranted: Bool

    /// Screen Recording: optional, enables window thumbnails. macOS fixes the answer for the life
    /// of the process, so this is what was true when arautils started.
    public let screenRecordingGranted: Bool
    private var askedForScreenRecording = false

    private var pollTimer: Timer?
    private var observer: NSObjectProtocol?

    public init() {
        accessibilityGranted = AXIsProcessTrusted()
        screenRecordingGranted = CGPreflightScreenCaptureAccess()
    }

    /// The first call shows the system's own prompt, which adds arautils to the Screen Recording
    /// list; later calls open the pane. Never called unless the user asks.
    public func requestScreenRecording() {
        if askedForScreenRecording {
            openScreenRecordingSettings()
        } else {
            askedForScreenRecording = true
            // Returns at once; when the system has already asked before, it shows nothing.
            if !CGRequestScreenCaptureAccess() { openScreenRecordingSettings() }
        }
    }

    public func openScreenRecordingSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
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

    /// Shows the system's own prompt, which adds arautils to the Accessibility list.
    public func requestAccessibility() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    public func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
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
