import AppKit

/// Tells when the frozen picture no longer fits what is behind it: other displays, another Space,
/// sleep or the lock screen.
@MainActor
public final class Interruptions {
    private var tokens: [(NotificationCenter, NSObjectProtocol)] = []

    public init(_ action: @escaping @MainActor () -> Void) {
        let workspace = NSWorkspace.shared.notificationCenter
        let sources: [(NotificationCenter, Notification.Name)] = [
            (.default, NSApplication.didChangeScreenParametersNotification),
            (workspace, NSWorkspace.activeSpaceDidChangeNotification), (workspace, NSWorkspace.willSleepNotification),
            (workspace, NSWorkspace.screensDidSleepNotification), (workspace, NSWorkspace.sessionDidResignActiveNotification),
            (DistributedNotificationCenter.default(), Notification.Name("com.apple.screenIsLocked")),
        ]
        tokens = sources.map { center, name in
            (center, center.addObserver(forName: name, object: nil, queue: .main) { _ in MainActor.assumeIsolated(action) })
        }
    }

    public func stop() {
        tokens.forEach { $0.removeObserver($1) }
        tokens = []
    }
}
