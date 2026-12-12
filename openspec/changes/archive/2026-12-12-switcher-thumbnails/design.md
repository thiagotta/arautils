# Design

## Context

Builds on `switcher-foundation` (see `docs/architecture.md`). The layout engine already accepts per-tile aspect ratios and the row-navigation helper exists; the tile already has a slot. Visual and input decisions are fixed by `ux.md`.

## Goals / Non-Goals

**Goals:**
- Thumbnails never delay the panel and never run on the main thread.
- Pointer and repeat logic stay in the pure machine and coordinator, with tests.

**Non-Goals:**
- Capturing windows on other Spaces, live-updating (video) thumbnails, a full-size preview of the selection.

## Decisions

**1. `ThumbnailProviding` boundary.** `cached(for:)` is synchronous and main-actor (a dictionary read); `refresh(_:maxPixelHeight:deliver:)` starts asynchronous captures and delivers each image on the main actor. The coordinator applies cached images in the same run-loop turn as `present`, then requests a refresh ordered by distance from the selection. Results for a session that has ended are dropped by a session counter. *Informed by AltTab:* panel first, captures after, viewport first.

**2. ScreenCaptureKit one-shot captures.** `SCScreenshotManager.captureImage` with `SCContentFilter(desktopIndependentWindow:)`, cursor and shadow off, pixel size capped to the slot. The `SCShareableContent` window list is cached and refetched on a miss, at most once per second. At most two captures in flight (AltTab's measurements show more adds latency without throughput). *Alternative:* the private `CGSHWCaptureWindowList`; unnecessary on macOS 26.

**3. Cache policy.** One image per window id, replaced on each capture, dropped when the catalog no longer contains the window. Minimised windows are not captured (they are not on screen) and keep their last image. Nothing is captured while the panel is hidden: AltTab captures the focused window in the background to keep its cache warm, but that lights the system's recording indicator on every focus change, which a quiet utility should not do. The cost is that a window's first appearance in the switcher shows its icon for a moment.

**4. Authorisation gate.** Captures run only when `CGPreflightScreenCaptureAccess()` was true at launch, so arautils never causes the system prompt by itself. The onboarding button calls `CGRequestScreenCaptureAccess()` once (which adds arautils to the list), then opens the pane. The preflight value is fixed for the life of the process, hence "takes effect at the next start".

**5. Pointer.** The content view handles the pointer for all tiles. It reports `mouseMoved` (not `mouseEntered`, which fires for a resting pointer), ignored until the pointer is 12 pt from where it was when the panel appeared, and `mouseUp` through the content view to the coordinator: `pointerMoved(over:)` → machine `.select(i)`; `pointerActivated(i)` → machine `.activate(i)` → `commit(i)`, `endSession`. The passive panel receives mouse events without becoming key. A global mouse-down monitor, installed only while the panel is visible, cancels on clicks elsewhere.

**6. Key repeat.** `KeyRepeater` in `AraPlatform`: a hot-key press starts a one-shot timer for the initial delay, then a repeating timer at the repeat interval; each tick first checks `CGEventSource.keyState` for the key and the hold modifier and stops if either is up. Delay and interval come from the global `InitialKeyRepeat` and `KeyRepeat` defaults (units of 1/60 s) via the pure `KeyRepeatTiming`. *Informed by AltTab:* Carbon hot keys do not repeat and `NSEvent.keyRepeatInterval` does not track the user's setting.

**7. Row navigation.** The presenter owns the frames, so `SwitcherPresenting` gains `index(from:movingRows:)`, implemented with `TileLayout.index`. The coordinator turns ⌥↑ / ⌥↓ into a machine `.select`.

## Risks / Trade-offs

- [Cold cache: a window never seen in the switcher shows its icon first] → accepted in exchange for capturing only while the switcher is visible; an opt-in background warm-up can be a setting later.
- [ScreenCaptureKit calls can stall] → never awaited by UI; a stalled capture only leaves an older image.
- [Click-outside also reaches the clicked app] → accepted, matches Spotlight; swallowing needs an active tap.
- [Aspect ratios come from window size at session start] → tiles do not reshape if a window resizes mid-session, by design.
