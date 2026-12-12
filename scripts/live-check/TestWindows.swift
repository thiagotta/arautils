import AppKit

/// A small app with windows that nobody minds losing, for scripts/live-check.sh.
final class Delegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var windows: [NSWindow] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        let full: NSWindow.StyleMask = [.titled, .closable, .miniaturizable, .resizable]
        for (index, (title, style)) in [("Plain", full), ("Second", full), ("Unsaved", full), ("Fixed", [.titled])].enumerated() {
            let window = NSWindow(
                contentRect: NSRect(x: 60 + index * 40, y: 60 + index * 40, width: 260, height: 140),
                styleMask: style, backing: .buffered, defer: false
            )
            window.title = title
            window.isReleasedWhenClosed = false
            window.delegate = self
            if title == "Fixed" { window.collectionBehavior = .fullScreenNone }
            window.orderFrontRegardless()
            windows.append(window)
        }
        if let path = CommandLine.arguments.dropFirst().first {
            try? "\(ProcessInfo.processInfo.processIdentifier)".write(toFile: path, atomically: true, encoding: .utf8)
        }
        // Never outlive a check that was interrupted.
        DispatchQueue.main.asyncAfter(deadline: .now() + 60) { exit(0) }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard sender.title == "Unsaved" else { return true }
        let alert = NSAlert()
        alert.messageText = "AraUtils live check: this window has unsaved changes."
        alert.beginSheetModal(for: sender)
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply { .terminateNow }
}

let delegate = Delegate()
NSApplication.shared.delegate = delegate
NSApplication.shared.setActivationPolicy(.regular)
NSApplication.shared.run()
