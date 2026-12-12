import AppKit
import AraDesign
import AraPlatform
import SwiftUI

/// Explains the permissions AraUtils needs and shows their live status.
@MainActor
final class OnboardingWindowController {
    private let window: NSWindow

    init(permissions: Permissions) {
        let host = NSHostingController(rootView: OnboardingView(permissions: permissions))
        host.sizingOptions = [.preferredContentSize]
        window = NSWindow(contentViewController: host)
        window.styleMask = [.titled, .closable]
        window.title = "AraUtils"
        window.isReleasedWhenClosed = false
        window.collectionBehavior = .moveToActiveSpace
        window.center()
    }

    func show() {
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        // Activation is only a request, which macOS may decline; the window must come forward anyway.
        window.orderFrontRegardless()
    }
}

private struct OnboardingView: View {
    @ObservedObject var permissions: Permissions
    @State private var askedSystem = false

    var body: some View {
        OnboardingContent(
            accessibilityGranted: permissions.accessibilityGranted,
            showsAccessibilityHelp: askedSystem,
            screenRecordingGranted: permissions.screenRecordingGranted,
            requestAccessibility: {
                // The first request makes macOS add AraUtils to the Accessibility list and offer
                // to open System Settings; after that, go straight to the pane.
                if askedSystem {
                    permissions.openAccessibilitySettings()
                } else {
                    askedSystem = true
                    permissions.requestAccessibility()
                }
            },
            requestScreenRecording: permissions.requestScreenRecording
        )
    }
}

/// The onboarding layout as a function of permission state, so it can be rendered in snapshots.
struct OnboardingContent: View {
    let accessibilityGranted: Bool
    /// After the user has been to System Settings and the permission still does not apply.
    var showsAccessibilityHelp = false
    let screenRecordingGranted: Bool
    let requestAccessibility: () -> Void
    let requestScreenRecording: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.xl) {
            HStack(alignment: .center, spacing: Tokens.Space.lg) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 64, height: 64)
                VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                    Text(accessibilityGranted ? "AraUtils is ready" : "Window switching is off")
                        .font(.system(size: 22, weight: .bold))
                    Text(accessibilityGranted
                        ? "Hold ⌥ and press ⇥ to switch windows."
                        : "AraUtils needs your permission to see and switch between windows. It turns on as soon as you allow Accessibility.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            VStack(spacing: Tokens.Space.sm) {
                PermissionRow(
                    title: "Accessibility",
                    reason: "Lets AraUtils list your open windows and bring the one you choose to the front.",
                    note: showsAccessibilityHelp
                        ? "Already switched on there? Select AraUtils, remove it with −, then allow it again."
                        : nil,
                    granted: accessibilityGranted,
                    isPrimary: true,
                    action: requestAccessibility
                )
                PermissionRow(
                    title: "Screen Recording",
                    tag: "Optional",
                    reason: "Shows a picture of each window in the switcher. Without it you'll see app icons.",
                    note: "Pictures appear the next time AraUtils starts after you allow this.",
                    granted: screenRecordingGranted,
                    isPrimary: false,
                    action: requestScreenRecording
                )
            }
        }
        .padding(Tokens.Space.xl)
        .frame(width: 480, alignment: .leading)
    }
}

private struct PermissionRow: View {
    let title: String
    var tag: String?
    let reason: String
    /// Extra guidance shown until the permission is granted.
    var note: String?
    let granted: Bool
    /// Only the permission the app cannot work without gets the prominent button.
    let isPrimary: Bool
    let action: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: Tokens.Space.md) {
            Image(systemName: granted ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 20))
                .foregroundStyle(granted ? Color.green : Color.secondary)
                .accessibilityLabel(granted ? "Allowed" : "Not allowed yet")
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: Tokens.Space.sm) {
                    Text(title).font(.headline)
                    if let tag {
                        Text(tag)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(.quaternary, in: Capsule())
                    }
                }
                Text(reason)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let note, !granted {
                    Text(note)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if granted {
                Text("Allowed").foregroundStyle(.secondary)
            } else {
                if isPrimary {
                    Button("Open System Settings", action: action).buttonStyle(.borderedProminent)
                } else {
                    Button("Open System Settings", action: action).buttonStyle(.bordered)
                }
            }
        }
        .padding(Tokens.Space.md)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: Tokens.Radius.tile, style: .continuous))
    }
}
