import AppKit
import AraCore

/// The open windows of AraUtils, the one used last first.
///
/// A menu bar app has no Dock icon and is not in ⌘⇥, so a window that gets behind others is lost.
/// While a window is open AraUtils is therefore an ordinary app, and a menu bar app again after.
@MainActor
final class AppWindows {
    struct Entry: Equatable {
        let window: NSWindow
        /// How the switcher calls it; nil for the window's own title.
        let name: String?
        @MainActor var title: String { if let name { name } else { window.title } }
    }

    private(set) var open: [Entry] = []
    /// The window that has the keyboard, if it is one of these.
    private(set) var focused: NSWindow?
    /// Called after any change of the above.
    var onChange: (() -> Void)?
    private let setInDock: (Bool) -> Void
    private var tokens: [NSObjectProtocol] = []

    init(setInDock: @escaping (Bool) -> Void = { NSApp.setActivationPolicy($0 ? .regular : .accessory) }) {
        self.setInDock = setInDock
        func observe(_ name: Notification.Name, _ handler: @escaping @MainActor (AppWindows, NSWindow) -> Void) {
            tokens.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { [weak self] note in
                let window = note.object as? NSWindow
                MainActor.assumeIsolated {
                    guard let self, let window, self.contains(window) else { return }
                    handler(self, window)
                }
            })
        }
        observe(NSWindow.didBecomeKeyNotification) { $0.becameKey($1) }
        observe(NSWindow.didResignKeyNotification) { windows, window in
            guard windows.focused === window else { return }
            windows.focused = nil
            windows.onChange?()
        }
        observe(NSWindow.willCloseNotification) { $0.closed($1) }
    }

    /// Opens a window, or brings it to the front.
    func show(_ window: NSWindow, as name: String? = nil) {
        if !contains(window) {
            open.insert(Entry(window: window, name: name), at: 0)
            // Before the app becomes active: otherwise its menu bar would stay away.
            if open.count == 1 { setInDock(true) }
        }
        // A hidden app keeps its windows to itself, even while others are in front.
        if NSApp.isHidden { NSApp.unhideWithoutActivation() }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        // Activation is only a request, which macOS may decline; the window must come forward anyway.
        window.orderFrontRegardless()
        onChange?()
    }

    /// Brings the window used last to the front. Returns false when none is open.
    @discardableResult
    func bringForward() -> Bool {
        guard let entry = open.first else { return false }
        show(entry.window)
        return true
    }

    func contains(_ window: NSWindow) -> Bool { open.contains { $0.window === window } }

    private func becameKey(_ window: NSWindow) {
        guard let index = open.firstIndex(where: { $0.window === window }) else { return }
        open.insert(open.remove(at: index), at: 0)
        focused = window
        onChange?()
    }

    private func closed(_ window: NSWindow) {
        open.removeAll { $0.window === window }
        if focused === window { focused = nil }
        onChange?()
        guard open.isEmpty else { return }
        // The window is still on screen here, and would be left there without an app.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.open.isEmpty else { return }
            self.setInDock(false)
        }
    }
}

/// Follows what the user does in System Settings after a button here led there, and tells when it
/// is done. Nothing happens if it never is.
@MainActor
final class ReturnTrip {
    private var timer: Timer?
    private let interval: TimeInterval
    private let patience: TimeInterval

    init(interval: TimeInterval = 1, patience: TimeInterval = 600) {
        self.interval = interval
        self.patience = patience
    }

    var isWaiting: Bool { timer != nil }

    /// - Parameters:
    ///   - look: asks for the state anew; the answer may come later.
    ///   - isDone: whether it has been allowed.
    func wait(look: @escaping @MainActor () -> Void = {}, until isDone: @escaping @MainActor () -> Bool, then arrive: @escaping @MainActor () -> Void) {
        cancel()
        let end = Date().addingTimeInterval(patience)
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if Date() > end {
                    self.cancel()
                } else if isDone() {
                    self.cancel()
                    arrive()
                } else {
                    look()
                }
            }
        }
    }

    func cancel() {
        timer?.invalidate()
        timer = nil
    }
}
