import AraCore
import CaptureCore
import Combine
import Foundation
import LayoutCore
import ServiceManagement
import SwitcherCore

/// The user's settings, kept in the app's preferences. Every change is saved at once.
@MainActor
final class SettingsStore: ObservableObject {
    private static let menuBarIconKey = "app.showsMenuBarIcon"
    private let defaults: UserDefaults?

    @Published var switcher: SwitcherSettings {
        didSet {
            guard switcher != oldValue else { return }
            for (key, value) in switcher.stored { defaults?.set(value, forKey: key) }
        }
    }
    @Published var capture: CaptureSettings {
        didSet {
            guard capture != oldValue else { return }
            for (key, value) in capture.stored { defaults?.set(value, forKey: key) }
        }
    }
    @Published var layout: LayoutSettings {
        didSet {
            guard layout != oldValue else { return }
            for (key, value) in layout.stored { defaults?.set(value, forKey: key) }
        }
    }
    @Published var showsMenuBarIcon: Bool {
        didSet { defaults?.set(showsMenuBarIcon, forKey: Self.menuBarIconKey) }
    }

    /// Without `defaults`, nothing is read or saved.
    init(defaults: UserDefaults?) {
        self.defaults = defaults
        switcher = SwitcherSettings(reading: { defaults?.object(forKey: $0) })
        capture = CaptureSettings(reading: { defaults?.object(forKey: $0) })
        layout = LayoutSettings(reading: { defaults?.object(forKey: $0) })
        showsMenuBarIcon = defaults?.object(forKey: Self.menuBarIconKey) as? Bool ?? true
    }
}

/// Whether AraUtils starts at login, as macOS sees it.
@MainActor
final class LoginItem: ObservableObject {
    enum State: Equatable { case off, on, needsApproval }

    @Published private(set) var state: State
    /// Why the last change did not happen.
    @Published private(set) var problem: String?

    init(state: State = .off, problem: String? = nil) {
        self.state = state
        self.problem = problem
    }

    func refresh() {
        let current: State = switch SMAppService.mainApp.status {
        case .enabled: .on
        case .requiresApproval: .needsApproval
        default: .off
        }
        guard current != state else { return }
        state = current
        problem = nil
    }

    func set(_ isOn: Bool) {
        problem = nil
        do {
            if isOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            Log.app.error("Login item: \(error.localizedDescription, privacy: .public)")
        }
        refresh()
        if (state != .off) != isOn {
            problem = isOn ? "macOS did not add AraUtils to the login items." : "macOS did not remove AraUtils from the login items."
        }
    }

    func openSystemSettings() { SMAppService.openSystemSettingsLoginItems() }
}
