# Tasks

Start when `switcher-polish` is finished. Task 1.2 decides how the overlay works and has to run in the main checkout, where AraUtils has its permissions; groups 4 and 5 change the same settings as that change.

## 1. Foundation and the question of speed

- [x] 1.1 Add `CaptureCore`, `CapturePlatform`, `CaptureUI` and their test targets to `Package.swift`; `scripts/test.sh` passes
- [x] 1.2 `ScreenFreezer` in `CapturePlatform`: one SDR picture per display without the pointer. Add `scripts/live-check.sh capture`, which reports time and pixel size per display. **Live check:** record in `design.md` the times over ten runs, whether the size is in physical pixels, whether clear panels leave the picture untouched, and whether an open menu survives. If the median is over 150 ms, use the fallback of decision 2 before going on

## 2. Core

- [x] 2.1 `SelectionGeometry` and `DisplaySnapshot`; unit tests for all drag directions, clamping to a display, rounding outwards at 1× and 2×, displays left of and above the first
- [x] 2.2 Window choice: filter and hit test; unit tests for covered windows, the desktop, tiny and invisible windows, and an unknown list
- [x] 2.3 `CaptureMachine`; unit tests for every transition in `ux.md`, pressing twice, the button going down while freezing, each interruption, and pictures that arrive late
- [x] 2.4 `CaptureSettings`, `CaptureDestination` and file names; unit tests for damaged values, a name that exists, and the plan when saving fails
- [x] 2.5 `CaptureShortcutRules`; unit tests for each reason in the settings spec, with ⇧ allowed
- [x] 2.6 `CaptureCoordinator` with the boundaries; unit tests with fakes for area, window, full screen, window gone, failed capture and failed saving

## 3. Platform and overlay

- [x] 3.1 Window list and capture of one window, with the cut from the frozen picture as fallback. **Live check:** a covered window is captured whole, without shadow
- [x] 3.2 PNG encoding with resolution, clipboard and file store; tests write to a temporary folder and a private pasteboard and check pixels, resolution and that nothing is replaced
- [x] 3.3 Tokens in `AraDesign` and `docs/design/design-system.md`, with the pattern "Capture overlay"
- [x] 3.4 Overlay panel and view; tests for the place of the size label at every edge. Snapshots: choosing, dragging, a tiny selection, a selection in each corner, a highlighted window, over a light and a dark picture, with increased contrast
- [x] 3.5 Confirmation and problem; snapshots for wide, tall and tiny captures, each text, light and dark, reduced transparency
- [ ] 3.6 VoiceOver: label of the overlay, announcement of the result. **Live check** — built; not seen: the user left VoiceOver for later (2026-12-14)

## 4. In the app

- [x] 4.1 `ShortcutRecorder` for either utility; the existing tests pass, new ones cover a shortcut used by the other utility and both letting go while recording
- [x] 4.2 `CaptureFeature` and its place in `AppDelegate`: shortcuts with and without Accessibility, released on quit, interruptions, the switcher ending a capture; unit tests for the shortcuts
- [x] 4.3 Menu items, status line, setup window texts, and the way there when Screen Recording is missing; snapshots of the setup window
- [x] 4.4 Settings page "Capture" under "Screenshots"; snapshots for each choice, recording, refused, and permission missing, light and dark
- [x] 4.5 Signposts for the budgets in `ux.md`

## 5. Documentation and checks

- [x] 5.1 `docs/screen-capture.md` with keys and options; a short section with a picture in README.md; modules in `docs/architecture.md`; a link in `docs/roadmap.md`; `scripts/readme-images.sh`
- [x] 5.2 `scripts/test.sh` and `openspec validate capture-area --strict` pass
- [ ] 5.3 **Live check** with a person at the Mac: paste into Mail, Slack and Preview at the right size; two displays with different scale; a full-screen app; Escape at every point; the Desktop as folder; Shottr running at the same time — seen by the user: window, full screen, a full-screen app; not seen: two displays (none at hand), VoiceOver, Mail and Slack, Shottr at the same time
- [x] 5.4 Gate 3 screen review in `ux-review.md`, with the measured budgets

## 6. QA

- [x] 6.1 `qa-review` skill, recorded in `qa.md`; add the capture journeys to its `references/journeys.md`

## Workflow follow-up

- Archive when neither review has an open Blocker or Major finding, and not at the same time as `switcher-polish`.
