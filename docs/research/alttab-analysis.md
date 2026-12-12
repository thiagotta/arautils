# How AltTab for macOS works

A study of [lwouis/alt-tab-macos](https://github.com/lwouis/alt-tab-macos) at release 11.11.0 (commit `9daadca`, December 2026), made by reading its source. AltTab is GPL-3.0; AraUtils is MIT, so this document records **mechanisms and macOS API behaviour** learned from it, and AraUtils implements them with its own code. Nothing here is copied from AltTab's source.

Measurements quoted are the AltTab authors' own, taken from their comments.

## 1. Shape of the app

- Menu-bar accessory app (`LSUIElement`), pure AppKit, not sandboxed (the private APIs and Accessibility rule out the App Store).
- Launch is two-phase: everything up to a permission gate, then window discovery, panels and input once Accessibility is granted.
- Decision logic lives in pure "kernels" (reducers, resolvers, layout) that are unit-tested; the AppKit and IPC shell around them is thin. This is the main thing worth borrowing.
- State is mostly static singletons with thread ownership by convention. That would not pass Swift 6 strict concurrency and forces hand-written stub types in tests, so AraUtils uses injected protocols instead.

## 2. Keyboard: summon, cycle, commit

AltTab combines four mechanisms because no single one is sufficient.

| Need | Mechanism | Why |
|---|---|---|
| Hold-modifier + key chord (⌥⇥) | Carbon `RegisterEventHotKey` on the event dispatcher target | Matched before delivery, so the front app never sees the key. Works under Secure Input and needs no permission. Delivers pressed and released. |
| Modifier release (commit) | Listen-only `CGEventTap` for `flagsChanged` at the session level, on a dedicated run-loop thread | Carbon cannot express a modifier-only event. `flagsChanged` still flows under Secure Input. Requires Accessibility. |
| Keys while the panel is open | Local `NSEvent` monitor (the panel is key) | Ordinary key events once the panel is key. |
| Escape | A second, active tap enabled only during a session | System features hook Escape chords; an always-on active keyboard tap breaks input methods. |

Hard-won details:

- **Events arrive out of order or go missing.** The Carbon stream and the tap stream are not ordered relative to each other, and a hotkey "released" can be dropped. AltTab re-checks the physical modifier state after every handled event and polls while a session is open, so a lost release still commits.
- **A quick tap must switch without showing UI.** The panel appears after a 100 ms delay measured from the physical key press; releasing earlier focuses the target directly.
- **Carbon hotkeys do not auto-repeat.** Holding Tab is implemented with a timer using the user's `InitialKeyRepeat` and `KeyRepeat` defaults.
- **Taps get disabled** by timeouts, sleep, display sleep and screen lock; they are re-enabled on those events.
- **Caps Lock** shows up in tap flags but not in Carbon matching and must be masked out.
- Taking over ⌘⇥ is possible by disabling the system's symbolic hotkeys through SkyLight, and must be undone on every exit path because the setting persists.

## 3. Finding windows

There is no public API that lists all windows with titles and lets you act on them. AltTab merges two sources.

**Accessibility (semantic).** Per app: `AXUIElementCreateApplication(pid)`, then `kAXWindowsAttribute`; per window: role, subrole, title, minimised, size. The private `_AXUIElementGetWindow` maps an AX element to its `CGWindowID`, which is the stable identity. `kAXWindows` only returns windows on the current Space (including minimised ones and those of hidden apps).

**WindowServer (physical).** Private SkyLight calls list window ids across all Spaces (`CGSCopyWindowsWithOptionsAndTags`), batch-query pid, level, bounds, alpha and tags (`SLSWindowQueryWindows`), and stream lifecycle events (`SLSRegisterConnectionNotifyProc`). Minimised and full-screen state come from tag bits here. This plane is what makes other-Space windows visible.

Bridging the two for other-Space windows has no API: AltTab takes the app's focused and main window (not Space-restricted), elements delivered by AX notifications, and finally brute-forces AX element ids with `_AXUIElementCreateWithRemoteToken` under a time budget.

**Which elements are real windows.** Role `AXWindow` with subrole `AXStandardWindow`; dialogs only when titled; reject floating and system-dialog subroles, child windows, and anything under about 100×50 pt. Only apps with regular activation policy, watched for policy changes because some apps become regular after launch.

**Keeping the list fresh.**

- App launch and quit: KVO on `NSWorkspace.runningApplications` (the launch and terminate notifications miss some apps).
- One `AXObserver` per app, subscribed on the application element: window created, element destroyed, focused window changed, main window changed, title changed. Never `kAXFocusedUIElementChanged`, which harms some apps.
- Apps often are not ready for Accessibility at launch: subscriptions and reads are retried with backoff, and retried again when the app becomes frontmost, on wake and on unlock.
- A throttled full refresh on every summon acts as a safety net.

**Rules that prevent wrong results.**

- A failed read is not an empty answer. "Unknown" and "none" are kept distinct everywhere, otherwise a busy app loses its windows.
- All Accessibility calls run off the main thread with a 1 s global messaging timeout (the default is 6 s), with a per-app concurrency cap.
- The summon path performs no blocking IPC; it reads a model that events keep current.

## 4. Most-recently-used order

- Each window carries a "focused at" stamp; order is derived by sorting. Windows never focused sort last, seeded once from on-screen z-order.
- Stamps are written only when something authoritative names the window: the app's own AX focused/main-window notification (debounced, because "raise all windows" produces bursts), a cross-app click, or one bounded read of the app's focused window after an app activation.
- WindowServer focus and order events are not treated as user intent, and AltTab's own switch does not write the order: it waits for the system to report the result, so a failed focus leaves the order untouched.

## 5. Focusing the chosen window

`NSRunningApplication.activate` is advisory since macOS 14 and cannot target a window. The reliable sequence, run off the main thread, is:

1. If minimised, set `kAXMinimizedAttribute` to false.
2. `GetProcessForPID`, then `_SLPSSetFrontProcessWithOptions(psn, windowID, userGenerated)`. Passing the window id fronts the process and raises only that window; for another Space it also switches Space.
3. `SLPSPostEventRecordTo` with two synthetic event records addressed to the window, which makes it the key window. (This technique originates in the MIT-licensed [yabai](https://github.com/koekeishiya/yabai) window manager.)
4. `AXUIElementPerformAction(window, kAXRaiseAction)`. This is the only step that needs the app to answer, so a hung app is still fronted.

The switcher panel is hidden visually at commit but ordered out only after step 2, otherwise the app being left can re-front itself. Windowless apps are opened with `NSWorkspace.openApplication`.

Other actions: close presses the window's AX close button; minimise and full screen set AX attributes; quit and hide use `NSRunningApplication`.

## 6. The switcher panel

- A single long-lived, borderless, **non-activating** `NSPanel` at pop-up-menu level that joins all Spaces. It becomes key without activating the app, so the frontmost app and menu bar do not change until commit.
- Hand-laid layer-backed views in one scroll view, no `NSCollectionView`; tiles are pooled; one shared selection layer; all implicit animations disabled.
- Layout is a pure function: a width and height budget as a share of the screen, a row height from a rows-per-screen setting, tile width from each window's aspect ratio clamped to a range, flow into centred rows, scroll past the budget. An "auto" size picks the largest tile size that fits without scrolling.
- Background is `NSGlassEffectView` on macOS 26.
- Shown on the screen of the focused window by default.
- The panel shows first with cached thumbnails or app icons; captures fill in afterwards in fixed slots so nothing reflows.

## 7. Thumbnails

- macOS 26: ScreenCaptureKit one-shot captures (`SCScreenshotManager`) with a cached `SCShareableContent` window list. Earlier systems use the private `CGSHWCaptureWindowList`.
- Captured at thumbnail pixel size, never upscaled. At most two captures in flight (their measurement: more parallelism adds latency without throughput), with a per-window throttle.
- Each window keeps its last image, which is what covers minimised and other-Space windows. The focused window is captured in the background so the cache is warm before the first summon.
- Needs Screen Recording permission; everything else works without it.

## 8. Permissions

- Accessibility is mandatory; Screen Recording is optional (thumbnails only).
- `AXIsProcessTrusted` can return a stale cached value. Changes are detected through the `com.apple.tcc.access.changed` Darwin notification rather than polling.
- After Accessibility is granted the app continues launching without a restart. If it is revoked while running, input is torn down and the app relaunches with a bounded retry.

## 9. Performance lessons

- Many AppKit calls are synchronous IPC to WindowServer: batch them, and skip setters whose value has not changed.
- `UserDefaults` reads are IPC: cache preferences in memory.
- Observers over polling; event taps enabled only while they can matter.
- Steady-state numbers they report: panel order-front 4–10 ms, layout 2–6 ms, a cycling step under 1 ms.

## 10. Feature inventory (for the roadmap)

Triggers: up to nine shortcuts, trackpad swipes, ⌘⇥ takeover, menu bar, CLI. Per-shortcut filters: active app only, current Space, current screen, minimised/hidden/full-screen windows, windowless apps, one tile per app, tab handling, ordering. Appearance: thumbnails, app icons or titles styles; sizes; theme; which screen; a preview of the selected window. In-switcher actions: arrows, close, minimise, full screen, quit, hide, search by typing, hover and click, middle-click close, drag files onto a tile. Tile information: thumbnail, icon, title, Dock badge, Space number, state markers. Exceptions per app. System: login item, updates, settings import/export, localisation, VoiceOver labels.

## What AraUtils does differently

- macOS 26 and Apple Silicon only, so no compatibility branches and ScreenCaptureKit everywhere.
- Swift 6 strict concurrency: a main-actor model, Sendable snapshots across threads, services injected behind protocols.
- Private symbols are resolved at run time with `dlsym` inside one module, each wrapped in an optional, so a symbol that disappears in a future macOS degrades a feature rather than failing to launch.
- In-session keys (Escape, arrows) are registered as Carbon hotkeys only while a session is open, so the panel never needs to become key and no active event tap is required.
- A snapshot mode renders every surface from fixtures for design review.
