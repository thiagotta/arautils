import AppKit
import AraCore
import AraPlatform
import CaptureCore
import CapturePlatform
import CaptureUI

/// Registers the capture shortcuts, lets go of them while one is being recorded, and goes back when
/// macOS refuses one. It touches no shortcut but its own.
@MainActor
final class CaptureShortcuts {
    struct System {
        /// Returns a way to let go of the shortcut again, or nil when macOS refuses.
        var register: @MainActor (KeyCombo, @escaping @MainActor () -> Void) -> (@MainActor () -> Void)?

        static var live: System {
            System { combo, action in
                guard let registration = HotkeyCenter.shared.register(combo, handler: { _ in action() }) else { return nil }
                return { HotkeyCenter.shared.unregister(registration) }
            }
        }
    }

    private let system: System
    private let action: (CaptureKind) -> Void
    private(set) var shortcuts: [CaptureKind: KeyCombo] = [:]
    /// Those that are set but that macOS did not give us.
    private(set) var unavailable: Set<CaptureKind> = []
    private var releases: [CaptureKind: @MainActor () -> Void] = [:]
    private var isOn = false
    private var isRecording = false

    init(system: System = .live, action: @escaping (CaptureKind) -> Void) {
        self.system = system
        self.action = action
    }

    func start(_ shortcuts: [CaptureKind: KeyCombo]) {
        self.shortcuts = shortcuts
        isOn = true
        engage()
    }

    func stop() {
        isOn = false
        engage()
    }

    /// Nil removes it. Returns false, with the old one back in place, when macOS refuses.
    func set(_ shortcut: KeyCombo?, for kind: CaptureKind) -> Bool {
        let old = shortcuts
        shortcuts[kind] = shortcut
        engage()
        guard unavailable.contains(kind) else { return true }
        shortcuts = old
        engage()
        return false
    }

    func setRecording(_ isRecording: Bool) {
        self.isRecording = isRecording
        engage()
    }

    private func engage() {
        releases.values.forEach { $0() }
        releases = [:]
        unavailable = []
        guard isOn, !isRecording else { return }
        for kind in CaptureKind.allCases {
            guard let combo = shortcuts[kind] else { continue }
            if let release = system.register(combo, { [weak self] in self?.action(kind) }) {
                releases[kind] = release
            } else {
                unavailable.insert(kind)
            }
        }
    }
}

/// Composition root for capturing: builds the real adapters and wires them together.
@MainActor
final class CaptureFeature {
    private let screen = SystemScreen()
    private let overlay = CaptureOverlayController()
    private let coordinator: CaptureCoordinator
    private var interruptions: Interruptions?
    private(set) var shortcuts: CaptureShortcuts!
    /// Whether macOS lets AraUtils see the screen.
    var isAllowed: () -> Bool = { false }
    /// Called instead of capturing when it does not.
    var onNotAllowed: () -> Void = {}
    /// Each area captured, to be kept in the settings.
    var onAreaCaptured: (PreviousArea) -> Void = { _ in } {
        didSet { coordinator.onAreaCaptured = onAreaCaptured }
    }

    private let notices = CaptureNoticeController()

    init() {
        coordinator = CaptureCoordinator(
            screen: screen, overlay: overlay, notices: notices, encoder: PNGEncoder(), clipboard: Clipboard(), store: CaptureStore(), reader: VisionReader()
        )
        notices.allowPointer = { PrivateSymbols.allowPointerInBackground() }
        notices.connect(to: coordinator)
        notices.onDragging = { $0 ? HotkeyCenter.shared.beginOwnDrag() : HotkeyCenter.shared.endOwnDrag() }
        shortcuts = CaptureShortcuts { [weak self] in self?.capture($0) }
        overlay.allowPointer = { PrivateSymbols.allowPointerInBackground() }
        overlay.connect(to: coordinator)
        overlay.onKeyboardLost = { [coordinator] in coordinator.interrupt() }
    }

    func start(_ settings: CaptureSettings) {
        apply(settings)
        shortcuts.start(settings.shortcuts)
        interruptions = Interruptions { [coordinator] in coordinator.interrupt() }
    }

    func stop() {
        interrupt()
        shortcuts.stop()
        interruptions?.stop()
        interruptions = nil
    }

    /// The shortcuts are set separately, because macOS can refuse them.
    func apply(_ settings: CaptureSettings) {
        coordinator.destination = settings.destination
        coordinator.folder = settings.folder
        coordinator.showsMagnifier = settings.showsMagnifier
        coordinator.adjustsBeforeCapturing = settings.adjustsBeforeCapturing
        coordinator.previousArea = settings.previousArea
    }

    /// Ends choosing without a capture.
    func interrupt() { coordinator.interrupt() }

    func capture(_ kind: CaptureKind) {
        guard isAllowed() else {
            Log.capture.info("Screen Recording is not allowed; showing the setup window")
            return onNotAllowed()
        }
        // Nothing to capture again yet: the menu item is dimmed, and the shortcut says no.
        if kind == .previousArea, coordinator.previousArea == nil { return NSSound.beep() }
        coordinator.trigger(kind)
    }

    /// From the menu, which must not be in the picture.
    func captureAfterMenu(_ kind: CaptureKind) {
        Task {
            await screen.menuHasClosed()
            capture(kind)
        }
    }
}
