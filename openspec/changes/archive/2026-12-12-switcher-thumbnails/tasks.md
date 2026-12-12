# Tasks

## 1. Core

- [x] 1.1 `SwitcherMachine`: `.select(Int)` and `.activate(Int)` inputs; unit tests for pointer selection, activation ending the session, out-of-range indexes
- [x] 1.2 `ThumbnailProviding` boundary and coordinator support: apply cached images on present, request refresh nearest-first, drop late deliveries; unit tests with a fake provider
- [x] 1.3 Coordinator pointer and row inputs (`pointerMoved`, `pointerActivated`, `pointerClickedOutside`, `moveRows`); unit tests with fakes
- [x] 1.4 `KeyRepeatTiming` in `AraCore`; unit tests for defaults and custom values

## 2. Platform

- [x] 2.1 `ThumbnailService` (ScreenCaptureKit): cached window list, two in flight, pixel cap, cache pruning, captures only while the panel is visible (live check: thumbnails appear and update; the recording indicator is off when the switcher is closed) — built; live check pending
- [x] 2.2 `Permissions`: Screen Recording status, request and settings link
- [x] 2.3 `KeyRepeater` and session keys for ↑ / ↓ (live check: holding ⇥ repeats and stops on release) — built; live check pending
- [x] 2.4 Debug and release builds share one permission identity; no silent ad-hoc signing; refuse to run outside the bundle

## 3. UI

- [x] 3.1 `TileView` thumbnail layer with outline; `SwitcherContentView` uses window aspect ratios when thumbnails are enabled and applies arriving thumbnails without relayout
- [x] 3.2 Pointer tracking in tiles, click-outside monitor in the panel controller, `index(from:movingRows:)`
- [x] 3.3 Onboarding: optional Screen Recording row
- [x] 3.4 Snapshot fixtures with generated thumbnails in varied aspect ratios, plus missing ones; onboarding states; verify `scripts/ux-snapshots.sh` writes them

## 4. Integration checks

- [x] 4.1 `scripts/test.sh` passes and `openspec validate switcher-thumbnails --strict` passes
- [x] 4.2 Gate 3 screen review recorded in `ux-review.md`

## Workflow follow-up

- Archive the change once the screen review has no open Blocker or Major finding.
