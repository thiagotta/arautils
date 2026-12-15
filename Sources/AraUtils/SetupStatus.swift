import AppKit
import AraCore
import Combine

/// Whether the switcher works, and what could get in its way, for the setup window.
@MainActor
final class SetupStatus: ObservableObject {
    @Published var isSwitcherRunning = false
    /// The app in front, if the user turned the shortcuts off in it.
    @Published var exceptedApp: String?
    /// Optional shortcuts macOS did not give us, as shown to the user.
    @Published var unavailableShortcuts: [String] = []
    /// Capture shortcuts macOS did not give us, as shown to the user.
    @Published var unavailableCaptures: [String] = []
    /// The name of another running switcher that uses ⌥⇥ by default.
    @Published private(set) var otherSwitcher: String?

    /// Only switchers whose default shortcut is ⌥⇥.
    private static let otherSwitchers: Set<String> = ["com.lwouis.alt-tab-macos"]
    private var observation: NSKeyValueObservation?

    init() {
        observation = NSWorkspace.shared.observe(\.runningApplications, options: .initial) { [weak self] _, _ in
            DispatchQueue.main.async { self?.refresh() }
        }
    }

    private var otherApplication: NSRunningApplication? {
        NSWorkspace.shared.runningApplications.first {
            $0.bundleIdentifier.map(Self.otherSwitchers.contains) == true && !$0.isTerminated
        }
    }

    private func refresh() {
        let name = otherApplication.map { $0.localizedName ?? "Another switcher" }
        if name != otherSwitcher { otherSwitcher = name }
    }

    /// Asks the other switcher to quit, as its own Quit command would.
    func quitOtherSwitcher() {
        guard let application = otherApplication else { return }
        Log.app.info("The user asked to quit \(application.bundleIdentifier ?? "", privacy: .public)")
        application.terminate()
    }
}
