import AppKit
import AraDesign
import AraCore
import AraPlatform
import SwiftUI
import SwitcherCore

/// Explains the permissions AraUtils needs and shows their live status.
@MainActor
final class OnboardingWindowController: NSObject, NSWindowDelegate {
    private let window: NSWindow
    private let permissions: Permissions
    private let windows: AppWindows
    private let trip = ReturnTrip()

    init(
        permissions: Permissions, status: SetupStatus, settings: SettingsStore, windows: AppWindows,
        retry: @escaping () -> Void, changeShortcut: @escaping () -> Void
    ) {
        self.permissions = permissions
        self.windows = windows
        let host = NSHostingController(rootView: AnyView(EmptyView()))
        host.sizingOptions = [.preferredContentSize]
        window = NSWindow(contentViewController: host)
        window.styleMask = [.titled, .closable]
        window.title = "AraUtils"
        window.isReleasedWhenClosed = false
        window.collectionBehavior = .moveToActiveSpace
        super.init()
        window.delegate = self
        host.rootView = AnyView(OnboardingView(
            permissions: permissions, status: status, settings: settings, retry: retry, changeShortcut: changeShortcut,
            requestAccessibility: { [weak self] in self?.requestAccessibility() }
        ))
        host.view.layoutSubtreeIfNeeded()
        window.center()
    }

    /// It is allowed in System Settings, which covers this window meanwhile. Not so for Screen
    /// Recording: there macOS asks to quit and reopen AraUtils, and this window must not cover that.
    private func requestAccessibility() {
        permissions.requestAccessibility()
        trip.wait(until: { [permissions] in permissions.accessibilityGranted }, then: { [weak self] in self?.comeBack() })
    }

    private func comeBack() {
        guard windows.contains(window) else { return }
        windows.show(window)
    }

    func windowWillClose(_ notification: Notification) {
        permissions.setWatchingScreenRecording(false)
        trip.cancel()
    }

    func show() {
        permissions.setWatchingScreenRecording(true)
        windows.show(window, as: "Setup")
    }
}

private struct OnboardingView: View {
    @ObservedObject var permissions: Permissions
    @ObservedObject var status: SetupStatus
    @ObservedObject var settings: SettingsStore
    let retry: () -> Void
    let changeShortcut: () -> Void
    let requestAccessibility: () -> Void

    var body: some View {
        OnboardingContent(
            accessibilityGranted: permissions.accessibilityGranted,
            isSwitcherRunning: status.isSwitcherRunning,
            shortcut: settings.switcher.shortcut,
            layoutModifiers: settings.layout.modifiers,
            // It gets in the way only while both use the same shortcut.
            otherSwitcher: settings.switcher.shortcut == SwitcherSettings.defaultShortcut ? status.otherSwitcher : nil,
            screenRecording: permissions.screenRecording,
            requestAccessibility: requestAccessibility,
            requestScreenRecording: permissions.requestScreenRecording,
            restart: {
                LaunchIdentity.reopenAfterExit()
                NSApp.terminate(nil)
            },
            retry: retry,
            changeShortcut: changeShortcut,
            quitOtherSwitcher: status.quitOtherSwitcher
        )
    }
}

/// The onboarding layout as a function of permission state, so it can be rendered in snapshots.
struct OnboardingContent: View {
    let accessibilityGranted: Bool
    let isSwitcherRunning: Bool
    let shortcut: KeyCombo
    /// Held with the arrows to arrange windows; nil when that is off.
    var layoutModifiers: Modifiers? = nil
    /// The name of another running switcher that may use the same shortcut.
    let otherSwitcher: String?
    let screenRecording: Permissions.ScreenRecording
    let requestAccessibility: () -> Void
    let requestScreenRecording: () -> Void
    let restart: () -> Void
    let retry: () -> Void
    let changeShortcut: () -> Void
    let quitOtherSwitcher: () -> Void

    private var explanation: String {
        if !accessibilityGranted {
            "AraUtils needs your permission to see and switch between windows. It turns on as soon as you allow Accessibility."
        } else if !isSwitcherRunning {
            "macOS did not give AraUtils the shortcut \(shortcut.display). Another app may be using it: quit that app and try again, or choose another shortcut."
        } else {
            "Hold \(shortcut.modifiers.symbols) and press \(KeyNames.symbol(shortcut.keyCode)) to switch windows. While the switcher is open, W closes a window, M minimizes it, F makes it full screen, H hides its app and Q quits it."
                + (layoutModifiers.map { " \($0.symbols) and an arrow key arrange the window in front." } ?? "")
        }
    }

    private var screenRecordingButton: String? {
        switch screenRecording {
        case .missing: "Allow…"
        case .allowedAfterRestart: "Restart"
        case .allowed: nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.xl) {
            HStack(alignment: .center, spacing: Tokens.Space.lg) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 64, height: 64)
                VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                    Text(isSwitcherRunning ? "AraUtils is ready" : "Window switching is off")
                        .font(.system(size: 22, weight: .bold))
                    Text(explanation)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if accessibilityGranted && !isSwitcherRunning {
                        HStack(spacing: Tokens.Space.sm) {
                            Button("Try Again", action: retry).buttonStyle(.borderedProminent)
                            Button("Change Shortcut…", action: changeShortcut).buttonStyle(.bordered)
                        }
                        .padding(.top, Tokens.Space.xs)
                    }
                }
            }

            VStack(spacing: Tokens.Space.sm) {
                PermissionRow(
                    title: "Accessibility",
                    reason: "Lets AraUtils list your open windows and bring the one you choose to the front.",
                    granted: accessibilityGranted,
                    buttonTitle: accessibilityGranted ? nil : "Allow…",
                    action: requestAccessibility
                )
                PermissionRow(
                    title: "Screen Recording",
                    reason: screenRecording == .allowedAfterRestart
                        ? "Restart AraUtils to take screenshots and show window pictures."
                        : "Needed for screenshots, and for pictures of each window in the switcher. Switching works without it.",
                    granted: screenRecording != .missing,
                    buttonTitle: screenRecordingButton,
                    action: screenRecording == .allowedAfterRestart ? restart : requestScreenRecording
                )
                if let otherSwitcher {
                    OtherSwitcherRow(name: otherSwitcher, quit: quitOtherSwitcher)
                }
            }
        }
        .padding(Tokens.Space.xl)
        .frame(width: 480, alignment: .leading)
    }
}

private struct PermissionRow: View {
    let title: String
    let reason: String
    let granted: Bool
    /// The one thing to do about this permission, or nil when nothing is left to do.
    let buttonTitle: String?
    let action: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: Tokens.Space.md) {
            Image(systemName: granted ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 20))
                .foregroundStyle(granted ? Color.green : Color.secondary)
                .accessibilityLabel(granted ? "Allowed" : "Not allowed yet")
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(reason)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let buttonTitle {
                Button(buttonTitle, action: action).buttonStyle(.borderedProminent)
            } else {
                Text("Allowed").foregroundStyle(.secondary)
            }
        }
        .padding(Tokens.Space.md)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: Tokens.Radius.tile, style: .continuous))
    }
}

/// Advice, not a missing step, hence the plain button.
private struct OtherSwitcherRow: View {
    let name: String
    let quit: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: Tokens.Space.md) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 18))
                .foregroundStyle(.orange)
                .accessibilityLabel("Warning")
            VStack(alignment: .leading, spacing: 2) {
                Text("\(name) is running").font(.headline)
                Text("It normally uses ⌥⇥ too, so both switchers could open.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button("Quit \(name)", action: quit).buttonStyle(.bordered)
        }
        .padding(Tokens.Space.md)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: Tokens.Radius.tile, style: .continuous))
    }
}
