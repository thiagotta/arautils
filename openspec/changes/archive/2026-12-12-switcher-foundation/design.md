# Design

## Context

Greenfield Swift package. Constraints: macOS 26 on Apple Silicon only, Swift 6 language mode, built with the Command Line Tools (no Xcode), MIT licence (AltTab's GPL source informs API knowledge only; see `docs/research/alttab-analysis.md`). Module layout and principles are in `docs/architecture.md`; visuals are fixed by `ux.md`.

## Goals / Non-Goals

**Goals:**
- All switching logic unit-testable without AppKit, Accessibility or a running app.
- No blocking IPC on the main thread; no IPC at all on the summon path.
- A structure that the screenshot utility can later reuse (hotkeys, permissions, design tokens, HUD panel).

**Non-Goals:**
- Other-Space windows, thumbnails, pointer input, settings. The catalog and layout are shaped so these can be added without rework.

## Decisions

**1. Pure state machine + coordinator.** `SwitcherMachine` (value type) maps inputs to effects and knows only an item count and a selection. `SwitcherCoordinator` (`@MainActor`) snapshots the catalog at session start and executes effects through `SwitcherPresenting`, `WindowFocusing`, `SessionKeyRegistering` and `Scheduling` protocols. *Alternative:* a controller holding AppKit objects directly, as AltTab does with static state; rejected because the tricky event orderings (quick tap, lost release, cancel-then-release) are exactly what needs unit tests.

**2. Carbon hotkeys for every key, session-scoped for Escape and arrows.** ⌥⇥ and ⌥⇧⇥ are registered permanently; ⌥⎋, ⌥⇧⎋, ⌥←, ⌥→, ⌥⇧← and ⌥⇧→ only while a session is open. Carbon hotkeys are consumed before delivery, work under Secure Input, need no permission and no active event tap. *Alternative:* key panel + local monitor (AltTab); rejected per `ux.md`.

**3. Modifier release via listen-only event tap plus polling.** A `flagsChanged` tap on its own run-loop thread reports ⌥ going up. Because that stream can drop or reorder events, the coordinator also checks the physical modifier state after every hotkey event and on a 30 ms timer while a session is open. The poll is the correctness guarantee; the tap is the latency optimisation. The tap is re-enabled when the system disables it and after wake.

**4. Accessibility-only window discovery, rescan on event.** One `AXObserver` per regular app subscribed on the application element (window created, element destroyed, focused/main window changed, title changed, miniaturised, deminiaturised). Structural events trigger a debounced (50 ms) off-main rescan of that app's `kAXWindows`, which replaces the app's entries in the catalog. A failed scan is reported as "no answer" and retried (0.2, 1, 2, 5 s) without touching existing entries. *Alternative:* the WindowServer event stream AltTab uses; deferred until other-Space support needs it, since it is a large private-API surface.

**5. MRU from authoritative signals only.** A monotonic stamp per window, written when the frontmost app's AX focused/main-window notification names a window, and after app activation via one off-main read of the app's focused window. Initial order is seeded from `CGWindowListCopyWindowInfo` z-order. arautils' own commit does not write the stamp; the resulting system notifications do. The catalog also tracks which listed window, if any, has focus: app activation clears it until that app names a listed window, so a summon from the desktop or an unlisted window selects the first tile rather than skipping it.

**6. Focus sequence with run-time-resolved private symbols.** Off-main: un-minimise via AX if needed; `GetProcessForPID` + `_SLPSSetFrontProcessWithOptions(psn, wid, userGenerated)`; two `SLPSPostEventRecordTo` records to make the window key; `kAXRaiseAction`. Symbols are looked up with `dlsym` in `AraPlatform.PrivateSymbols`; if the SkyLight symbols are missing the focuser falls back to `NSRunningApplication.activate` + AX raise. Hidden apps are unhidden first with `NSRunningApplication.unhide()`. A generation counter drops superseded requests.

**7. Layout as a pure function.** `TileLayout.compute(aspectRatios:container:metrics:)` returns tile frames, content size and panel size, trying each size class in turn. The UI only positions views.

**8. Passive panel.** Borderless `.nonactivatingPanel`, `canBecomeKey == false`, level `.popUpMenu`, `[.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]`, `NSGlassEffectView` background. Created once and reused; tiles are pooled; implicit layer animations disabled.

**9. Snapshot mode.** `AraUtils --snapshots <dir>` renders the panel content from fixtures in light and dark at several volumes to PNG, without permissions. Offscreen rendering cannot show Liquid Glass, so snapshots use the opaque fallback background over a backdrop; glass is verified live.

**10. Permission detection.** `AXIsProcessTrusted()` re-checked on the `com.apple.tcc.access.changed` Darwin notification and on a 1 s timer while the onboarding window is open.

## Risks / Trade-offs

- [Private symbols change in a future macOS] → resolved lazily as optionals with a public-API fallback; isolated in one file.
- [AX-only discovery misses windows of apps that never answer] → retries, plus a throttled full rescan on every summon.
- [⌥⇥ conflicts with apps that use it] → accepted for now; customisable shortcuts and per-app exceptions are on the roadmap.
- [Session hotkeys shadow ⌥← / ⌥→ briefly] → only while a session is open, when the user's intent is switching.
- [Rescan-on-event is more IPC than incremental updates] → debounced per app and off-main; revisit with the WindowServer stream.
- [Glass cannot be snapshot-tested] → recorded as a live-only check in `ux-review.md`.
