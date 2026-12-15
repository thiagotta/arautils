import AppKit

/// A small app with windows that nobody minds losing, for scripts/live-check.sh.
final class Delegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var windows: [NSWindow] = []
    private var tabs: [NSWindow] = []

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
        for number in 1...3 {
            let tab = NSWindow(contentRect: NSRect(x: 300, y: 300, width: 320, height: 180), styleMask: full, backing: .buffered, defer: false)
            tab.title = "Tab \(number)"
            tab.isReleasedWhenClosed = false
            tab.tabbingMode = .preferred
            if let first = tabs.first { first.addTabbedWindow(tab, ordered: .above) } else { tab.orderFrontRegardless() }
            tabs.append(tab)
        }
        tabs[0].tabGroup?.selectedWindow = tabs[0]
        listen("nextTab") { $0.tabs[0].tabGroup?.selectedWindow = $0.tabs[1] }
        listen("badge") { _ in NSApp.dockTile.badgeLabel = "7" }
        listen("colors") { $0.windows[0].backgroundColor = .red; $0.windows[1].backgroundColor = .blue }
        listen("openMenu") { $0.openMenu() }
        listen("closeMenu") { $0.menu.cancelTrackingWithoutAnimation() }
        listen("dragWindow") { $0.openDragWindow() }
        listen("closeAll") { delegate in (delegate.windows + delegate.tabs).forEach { $0.close() } }
        if let path = CommandLine.arguments.dropFirst().first {
            try? "\(ProcessInfo.processInfo.processIdentifier)".write(toFile: path, atomically: true, encoding: .utf8)
        }
        // Never outlive a check that was interrupted.
        DispatchQueue.main.asyncAfter(deadline: .now() + 60) { exit(0) }
    }

    private let menu = NSMenu()

    private func openMenu() {
        menu.removeAllItems()
        for number in 1...6 { menu.addItem(withTitle: "Test item \(number)", action: nil, keyEquivalent: "") }
        // Returns only once the menu has closed.
        DispatchQueue.main.async { self.menu.popUp(positioning: nil, at: NSPoint(x: 500, y: 500), in: nil) }
    }

    /// What the live check asks for that cannot be done from outside.
    private func listen(_ name: String, _ action: @escaping (Delegate) -> Void) {
        DistributedNotificationCenter.default().addObserver(forName: .init("app.arautils.TestWindows." + name), object: nil, queue: .main) { [unowned self] _ in action(self) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        guard !hasVisibleWindows else { return true }
        windows[0].title = "Reopened"
        windows[0].makeKeyAndOrderFront(nil)
        return false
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

extension Delegate {
    /// A window on top to drag a file from, for `live-check.sh drag`.
    func openDragWindow() {
        let window = NSWindow(contentRect: NSRect(x: 420, y: 420, width: 240, height: 140), styleMask: [.titled], backing: .buffered, defer: false)
        window.title = "Drag source"
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.contentView = DragSource()
        window.orderFrontRegardless()
        // Where a drag starts is the app in front, as the Finder would be.
        NSApp.activate(ignoringOtherApps: true)
    }
}

/// Starts dragging a file of its own and says how the drag ended.
final class DragSource: NSView, NSDraggingSource {
    private var isDragging = false
    private let file = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AraUtils live check.txt")

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {}

    override func mouseDragged(with event: NSEvent) {
        guard !isDragging else { return }
        isDragging = true
        try? "Nothing to see.".write(to: file, atomically: true, encoding: .utf8)
        let item = NSDraggingItem(pasteboardWriter: file as NSURL)
        item.setDraggingFrame(NSRect(x: 20, y: 20, width: 64, height: 64), contents: NSImage(named: NSImage.multipleDocumentsName))
        beginDraggingSession(with: [item], event: event, source: self)
        tell("dragBegan")
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .copy }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        isDragging = false
        tell("dragEnded")
    }

    private func tell(_ name: String) {
        DistributedNotificationCenter.default().postNotificationName(.init("app.arautils.TestWindows." + name), object: nil, userInfo: nil, deliverImmediately: true)
    }
}

let delegate = Delegate()
NSApplication.shared.delegate = delegate
NSApplication.shared.setActivationPolicy(.regular)
NSApplication.shared.run()
