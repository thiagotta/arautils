# Architecture

AraUtils is one menu-bar app that hosts several utilities. The window switcher came first, screen capture second. Target: macOS 26, Apple Silicon, Swift 6 language mode, Swift Package Manager only (builds with the Command Line Tools; Xcode is not required).

## Principles

1. **Pure core, thin shell.** Every decision (ordering, filtering, session state, layout) is a pure value type or function with no AppKit or IPC. The shell translates system events into inputs and executes the effects that come back.
2. **Protocols at every system boundary.** Anything that talks to macOS (Accessibility, hotkeys, capture, focus) sits behind a protocol defined next to the core that uses it, and is injected at the composition root. Tests use small fakes.
3. **Main actor owns state; blocking calls never run on it.** Accessibility and capture calls run on background queues or actors and return `Sendable` snapshots.
4. **Private APIs are quarantined.** Only `AraPlatform` resolves private symbols, at run time, each as an optional.
5. **Features are vertical slices.** A utility is a `<Feature>Core` + `<Feature>Platform` + `<Feature>UI` trio. Shared code moves to an `Ara*` module only when a second feature needs it.

## Modules

```
AraUtils (executable)        composition root, menu bar, onboarding, snapshot mode
 ├─ SwitcherUI               panel, tiles (AppKit)            ─┐
 ├─ SwitcherPlatform         AX window source, focus, capture ─┤ implement protocols from
 │   └─ AraPlatform          hotkeys, modifier watcher,        │ SwitcherCore
 │                           permissions, private symbols     ─┘
 ├─ SwitcherCore             catalog, session machine, coordinator, layout (pure)
 ├─ LayoutPlatform           screens, window mover (AX)        ─ used by the executable
 ├─ LayoutCore               placements, planner, memory, settings (pure)
 ├─ CaptureUI                overlay, confirmation (AppKit)   ─┐ implement protocols from
 ├─ CapturePlatform          freezing, windows, PNG, files    ─┘ CaptureCore
 ├─ CaptureCore              session machine, geometry, settings, coordinator (pure)
 ├─ AraDesign                design tokens, shared HUD pieces
 └─ AraCore                  logging, key and modifier value types, small utilities
```

Dependency rule: `*Core` modules import only `AraCore` (and Foundation/CoreGraphics). `*UI` and `*Platform` never import each other. Only the executable sees everything.

| Module | Contents | Tested by |
|---|---|---|
| `AraCore` | `KeyCombo`, `Modifiers`, `Log`, `Debouncer` | unit tests |
| `AraDesign` | `Tokens` (spacing, radii, type, motion), glass container view | snapshots |
| `AraPlatform` | `HotkeyCenter` (Carbon), `ModifierWatcher` (event tap + polling), `KeyboardLayout`, `KeyNames`, `SystemShortcuts`, `ShortcutTakeover`, `GuardProcess`, `Permissions`, `PrivateSymbols` | unit tests for the takeover; otherwise live |
| `arautils-guard` | A helper in the bundle that gives shortcuts of macOS back when AraUtils ends in any way | live check |
| `SwitcherCore` | `WindowCatalog`, `WindowAdmission`, `SwitcherMachine`, `SwitcherCoordinator`, `WindowAction`, `SwitcherSettings`, `SwitcherScope`, `WindowFilter`, `AppException`, `ShortcutRules`, `TileLayout`, `SearchLayout`, `WindowSearch`, `BrowserWindowPairing`, `SpaceLayout`, `WindowReconciler`, `FocusRepair`, `DockBadge`, boundary protocols | unit tests (the bulk of the suite) |
| `SwitcherPlatform` | `AXWindowSource`, `SpaceService`, `ScreenLocator`, `WindowFocuser`, `WindowOperator`, `ThumbnailService`, `AppIconCache`, `BrowserScripting`, `BrowserTabService`, `BrowserAccess`, `DockBadges`, `FileOpener` | live; browser scripting against a fake browser |
| `SwitcherUI` | `SwitcherPanelController`, `TileView`, `SearchFieldView`, `TabRowView`, `SearchKeyboard`, fixtures | snapshot gallery |
| `LayoutCore` | `LayoutScreen`, `Placement`, `LayoutGeometry`, `LayoutPlanner`, `LayoutMemory`, `LayoutSettings` | unit tests (every cell of the key table) |
| `LayoutPlatform` | `LayoutScreens` (AppKit and WindowServer frames), `WindowMover` (Accessibility, off the main thread) | unit tests for the conversion; live check |
| `CaptureCore` | `CaptureMachine`, `CaptureCoordinator`, `SelectionGeometry`, `WindowChoice`, `CaptureSettings`, `CaptureShortcutRules`, `CaptureFileName`, `CaptureNotice`, boundary protocols | unit tests |
| `CapturePlatform` | `ScreenFreezer`, `SystemScreen`, `PNGEncoder`, `Clipboard`, `CaptureStore`, `Interruptions` | unit tests for encoding, clipboard and files; live check |
| `CaptureUI` | `CaptureOverlayController`, `OverlayView`, `CaptureNoticeController`, fixtures | snapshot gallery; tests for the size label |
| `AraUtils` | `AppDelegate`, `MenuBarController`, `OnboardingWindow`, `SettingsStore`, `SettingsWindow`, `ShortcutRecorder`, `ShortcutControl`, `SnapshotRunner` | unit tests for recording and shortcut control; launch + snapshots |

## Switcher data flow

```
 Carbon hotkeys ─┐                       ┌─► SwitcherPresenting (panel)
 ModifierWatcher ┼─► SwitcherCoordinator ┼─► WindowFocusing (focus sequence)
 timers ─────────┘     │   ▲             └─► ThumbnailProviding
                       ▼   │ effects
                  SwitcherMachine (pure state machine)
                       ▲
                       │ ordered snapshot
 AX observers ─► AXWindowSource ─► WindowCatalog (pure, MRU + filtering)
 NSWorkspace ──┤
 SpaceService ─┘ (WindowServer census)
```

- `WindowCatalog` is a value type mutated only on the main actor by events from `AXWindowSource`. Summoning the switcher reads it; no app is asked anything on that path. The one exception is the shortcut for this screen, which with several displays asks the WindowServer where windows are (about 0.5 ms).
- Apps list only their windows on the Spaces that are showing. `SpaceService` takes a census of all windows from the WindowServer, and the pure `WindowReconciler` decides which other windows to look up and which are merely closed windows still in memory. Without the private symbols behind it, the switcher lists the current Space only.
- `SwitcherMachine` maps inputs (`trigger`, `holdReleased`, `move`, `cancel`, `showDelayElapsed`, …) to effects (`present`, `select`, `commit`, `dismiss`, …). It knows nothing about windows beyond a count.
- Settings are a pure value (`SwitcherSettings`) that `SettingsStore` saves and publishes. The catalog always holds every window; the filter applies when a session opens.
- Window actions are requests: `WindowOperator` reports only whether the app accepted, and tiles change when the catalog sees what happened. After an action the machine is disarmed, so releasing the modifier does not bring a window straight back.
- `SwitcherCoordinator` owns a machine, takes a snapshot of the catalog when a session opens, and executes effects against the injected protocols.

## Search

Searching is a mode of the session: the machine ignores the hold modifier, and indices count results instead of windows. `WindowSearch` ranks windows and tabs; the coordinator maps indices back.

The panel becomes the key window without activating AraUtils, so typing goes through a real text field and the app in front stays active. `SearchKeyboard` sees key events first: it removes the modifier still held from opening the switcher, and keeps ⌘ shortcuts from AraUtils' own menu. On Return the panel goes before the window is focused.

Tabs come from the browsers' scripting interfaces. `BrowserScripting` builds the Apple events itself and runs on one queue per browser, with a second of patience per answer. Safari's window ids are the WindowServer's; Chromium's windows are paired by position and title. macOS is asked for permission first without prompting; only a click on Allow… prompts. Tabs live in the coordinator's search state and go with it.

## Apps without windows, badges, dragging

An app without windows is a `WindowSnapshot` with `isApp` and an id made from its process id, so sessions, layout and search need no second kind of item. The catalog offers one only after a *complete* answer without a window: nothing skipped, and the WindowServer's census present. `WindowFocuser` reopens it, as the Dock would.

macOS lists only the front tab of a window with tabs, except while it is minimised; `WindowReconciler.tabsBehind` then tells the others by their missing entry in the census.

`DockBadges` reads the Dock's accessibility tree in the background when a session starts and every two seconds while it is open; the panel shows the last known badges until then. The content view takes part in drags of any kind to learn where the pointer is. `FileOpener` finds out in the background which apps open the dragged files, by their names only: looking into a file could make macOS ask for access to its folder.

## Layout data flow

```
 Carbon hot keys ─► LayoutShortcuts ─► LayoutFeature ─┬─► switcher open? SwitcherCoordinator.arrange (selected window)
                                                      └─► focused window from the catalog
                                                            │ frame from the WindowServer, screens from NSScreen
                                                            ▼
                                       LayoutMemory.situation ─► LayoutPlanner.step ─► WindowMover (background)
                                                            ▲                                   │
                                                            └──────── frame received ◄──────────┘
```

- A press asks no app anything on the main thread: the focused window comes from the catalog, its frame from the WindowServer (about half a millisecond).
- `LayoutMemory` recognises a placement by the frame the window last answered with, or by the frame a placement would have. While a request is under way, the next press goes on from where that one was taking the window. Requests for one window run one after the other in `WindowMover`, and one still waiting is replaced by a newer one.
- In the switcher a press is a `WindowAction.arrange`, so it disarms and re-arms like the other actions. `WindowArranging` is the boundary; `LayoutFeature` implements it.
- AraUtils' own windows are moved with `NSWindow.setFrame`, never through Accessibility.

## Capture data flow

A capture shortcut puts clear panels over every display at once, so clicks are ours from the first moment, and asks ScreenCaptureKit for one picture per display and the WindowServer for its list of windows, both off the main thread. Once all pictures are there, the panels show them dimmed and one of them takes the keyboard, without activating AraUtils. `CaptureMachine` turns pointer and keys into a target; the panels go before anything is delivered. A window is captured again by itself, or cut from the frozen picture when that fails. Deliveries run one after the other: cut and PNG encoding away from the main thread, then clipboard, then file, then the confirmation in the corner. A picture that does not come within 3 s counts as failed, so the clear panels can never lock the user out.

`ShortcutRecorder` records for either utility (`ShortcutPurpose`) and refuses a shortcut that the other one uses, also with ⇧, which steps backwards in the switcher. Capture shortcuts need no Accessibility and are registered by `CaptureShortcuts` on their own; opening the switcher ends a capture.

## Own windows

AraUtils is a menu bar app (`.accessory`) that becomes an ordinary one (`.regular`) while a settings, setup or About window is open. `AppWindows` keeps those windows in order of use and tells the catalog about them with facts from AppKit. They never go through Accessibility: asking about oneself from a background thread would run AppKit there. `WindowFocuser` and `WindowOperator` treat them apart for the same reason. The switcher panel cannot be hidden, as the app now can.

## Shortcuts of macOS

macOS keeps ⌘⇥ for itself unless it is switched off, and it then stays off after the app that did it has ended. `ShortcutTakeover` therefore writes a mark to the preferences and tells `arautils-guard` before it switches anything off. The guard waits on a pipe that closes when AraUtils ends, even by force, and then switches the shortcuts on again. The mark covers the case that both are gone: the next launch cleans up. Nothing is taken over without a working guard.

`ShortcutControl` lets go of all shortcuts while one is being recorded and while an app is in front in which the user turned them off.

## Concurrency

- `@MainActor`: catalog, coordinator, UI, hotkey handling (Carbon delivers on the main thread), AX observer callbacks (their run-loop source is on the main run loop; callbacks only enqueue work).
- Background concurrent queue: all AX reads and the focus sequence, under a 1 s global AX messaging timeout.
- Dedicated thread: the modifier event tap's run loop. The tap is listen-only, at the annotated session tap, and sees modifier changes and the left mouse button going down, of which it keeps only the app. During a drag, the switcher's Escape is sent on to that app, which cancels the drag; after a hand-over to another app, Escape stays AraUtils' until the button goes up.
- Actor: the capture worker inside `ThumbnailService`, limiting captures to two in flight. The image cache itself is main-actor. Captures run only while the panel is visible.
- Stale results are discarded by generation counters (per session and per app scan).

## Testing strategy

- **Unit** (`swift test` via `scripts/test.sh`): all pure types, plus the coordinator against fakes. Each OpenSpec scenario that describes logic maps to at least one test.
- **Snapshot gallery** (`scripts/ux-snapshots.sh`): renders every surface from fixtures to PNG for the `ux-design` skill's screen review. Needs no permissions.
- **Live check** (`scripts/live-check.sh`): runs the real window adapters, with AraUtils' own permissions, on the windows of a small throwaway app. It also shows the panel with made-up windows and checks that a search takes the keyboard and gives it back. It does not cover real key presses, the pointer or browsers, and needs an unlocked screen. `live-check.sh settings` checks only AraUtils' own window: Dock, switcher, hiding, every page. `live-check.sh search` checks only the panel while searching. `live-check.sh drag` drags a file of the test app over the panel and cancels it with the switcher's Escape; `drag real` and `drag real handover` do it through the running copy and its ⌥⇥. They move the pointer for a few seconds.
- **Live**: the Accessibility, focus and capture adapters can only be verified in a running, permitted app. Each change's `ux-review.md` records what was verified live.

## Build and signing

`scripts/build-app.sh [release|debug]` builds, assembles `build/AraUtils.app` and signs it with the local `arautils-dev` identity. macOS ties Accessibility and Screen Recording grants to bundle id plus certificate, so both configurations use the same bundle id, certificate and path, and the script fails rather than fall back to ad-hoc signing. The executable refuses to start the app outside its bundle (`swift run`), where it would ask for permissions under another identity.

## Specs and workflow

Behaviour is specified with [OpenSpec](https://github.com/Fission-AI/OpenSpec) under `openspec/`. Each change carries `proposal.md`, delta specs, `design.md`, `tasks.md`, plus `ux.md` and `ux-review.md` from the `ux-design` skill's three gates (design, plan review, screen review), and `qa.md` from the `qa-review` skill, which checks the built app against what the user was promised.
