# Tasks

## 1. Core

- [x] 1.1 `SelectionGeometry`: square, from the centre, moved, nudged by pixels, an edge moved by pixels, pointer snapped to pixels; tests at 1× and 2×, at every edge of a display, and the 4-point minimum
- [x] 1.2 `SelectionHandles`: eight handles, middle ones from 40 points, hit within 6 points, dragging each handle including across the opposite edge; tests
- [x] 1.3 `PreviousArea`: stored form, placing on its own display, on the one under the pointer, not at all; tests
- [x] 1.4 `CaptureMachine`: options, keys, modifiers, Space up, double-click, adjusting, magnifier and pointer effects, previous area; tests for every new row of `ux.md`, and that with both settings at their defaults the old tests pass unchanged
- [x] 1.5 `CaptureSettings`: magnifier, adjusting, previous area and the third shortcut, stored and damaged; tests
- [x] 1.6 `CaptureCoordinator`: options from the settings, `movePointer`, `onAreaCaptured`, previous area and its problem; tests with fakes

## 2. Platform and overlay

- [x] 2.1 `SystemScreen.movePointer(to:)` with the warp and the association call
- [x] 2.2 Magnifier layers and `MagnifierPlacement`; tests for each corner of a display and next to the size label
- [x] 2.3 Handles, cursors per handle, keys up and down, modifier changes and double-clicks in `OverlayView`
- [x] 2.4 Tokens `Capture.magnifierSize`, `magnifierPixels`, `handleSize`, `Color.captureGrid` in `AraDesign` and `docs/design/design-system.md`
- [x] 2.5 Snapshots: magnifier in the middle and in each corner, over light and dark, at 1× and 2×, next to the size label; adjusting with and without middle handles; increased contrast
- [x] 2.6 VoiceOver texts for the overlay and adjusting

## 3. In the app

- [x] 3.1 Third shortcut in `CaptureShortcuts`, `ShortcutPurpose` and the recorder; tests
- [x] 3.2 "Capture Previous Area" in the menu, dimmed without one
- [x] 3.3 Settings page: the third shortcut and the "Selecting" group; snapshots
- [x] 3.4 Signpost `capture.key`

## 4. Documentation and checks

- [x] 4.1 `docs/screen-capture.md` keys and options; README bullet if needed; roadmap status
- [x] 4.2 `scripts/test.sh` and `openspec validate capture-precision --strict` pass
- [x] 4.3 **Live check** (`scripts/live-check.sh capture`): summon still within 150 ms with the magnifier; a selection by keys is exact to the pixel; the magnifier is not in the capture; arrow key → pointer moved within 8 ms; adjusting by keys and Return; the previous area again
- [x] 4.4 **With a person at the Mac:** magnifier while aiming, Space, ⇧ and ⌥ while dragging, handles, the previous area shortcut
- [x] 4.5 Gate 3 screen review in `ux-review.md`, with the measured budgets

## 5. QA

- [x] 5.1 `qa-review` skill, recorded in `qa.md`; add the precision journeys to its `references/journeys.md`
