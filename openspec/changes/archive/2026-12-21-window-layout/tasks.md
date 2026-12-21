# Tasks

## 1. Pure layout core

- [x] 1.1 Add `Arrow` to `AraCore` and the `LayoutCore` target with its test target in `Package.swift`; verify `scripts/test.sh` builds both.
- [x] 1.2 `Screen`, `Placement` and frame splitting from the usable frame (halves meet exactly, quarters, fill); verify unit tests for odd widths and heights.
- [x] 1.3 `LayoutPlanner.step`: every cell of the ux.md flow table and the four ⇧ directions, with one, two side-by-side, two stacked and three screens of different sizes; verify a table-driven test per cell, including wrapping and "no screen there".
- [x] 1.4 Travel order and directional neighbour rules (design 3); verify tests for screens offset vertically and with a gap.
- [x] 1.5 `LayoutPlanner.align` for fixed-size and oversized windows (design 7); verify tests for each placement and the clamp at the screen edge.
- [x] 1.6 `LayoutMemory`: recognition by received frame, by placement frame, free after a manual move; restore frame kept, replaced, dropped on close; restore on another screen and centred fallback; verify unit tests for the spec's "Placement is read from the window" and "Going back to before" scenarios.
- [x] 1.7 Intended outcomes for quick presses (design 5); verify the three-screens ← ← ← test: left half of the rightmost, right half of the middle, its old size on the middle.
- [x] 1.8 `LayoutSettings` with defaults, nil = off, and `problem(with:…)` for every refusal reason; verify unit tests per reason, including subsets of switcher modifiers.

## 2. Platform

- [x] 2.1 `LayoutPlatform` target: `Screens` converting `NSScreen` frames to top-left coordinates; verify a unit test with a fake primary height and a screen above the primary.
- [x] 2.2 `WindowMover` (design 6): enhanced-UI switch, size/position/size, read-back, align, minimise, full-screen refusal, off the main thread, per-window serial queue dropping superseded requests; verify by live check 5.2.
- [x] 2.3 Own windows through `NSWindow.setFrame` (design 8); verify by live check 5.2 on the settings window.
- [x] 2.4 `LayoutShortcuts` registers the eight layout combinations through `HotkeyCenter`, collect failed ones, let go while recording and in excepted apps, and only with Accessibility; verify unit tests for the control and live check 5.2.

## 3. Feature and switcher

- [x] 3.1 `LayoutFeature`: target from `focusedWindow`, frame from `ScreenLocator.frames`, planner, mover, memory updates from received frames and closed windows, alert sound on refusal, `layout.arrange` signposts; verify the refusal cases (no window, full screen) in live checks 5.2 and 5.3, since the feature is glue over AppKit and Accessibility.
- [x] 3.2 `WindowArranging` in `SwitcherCore`; coordinator disarms and re-arms on refusal; `LayoutFeature` refuses minimised and app-without-window tiles; verify coordinator tests.
- [x] 3.3 Routing while the panel is visible, session keys for hold ∪ layout modifiers when needed (design 10); verify coordinator tests and live check 5.2.
- [x] 3.4 ⇧ ignored for stepping back while an extra layout modifier is down; verify a coordinator test for the switcher-session scenario.
- [x] 3.5 `SwitcherSettings.problem` refuses switcher shortcuts that include the layout modifiers; verify unit tests.

## 4. Settings and copy

- [x] 4.1 `SettingsStore` persists `LayoutSettings`; verify a test for missing and damaged values.
- [x] 4.2 Recorder modifier-only mode (`ShortcutPurpose.layout`): only arrows complete, Escape cancels, refusals shown; verify recorder unit tests.
- [x] 4.3 Window Layout › Keyboard page: field with ↺ and ✕, legend following the modifiers, off line, problems, other-app warning, no-permission line, per ux.md copy; add snapshot fixtures (default, off, refused, other app holds keys, no permission) in light and dark; verify `scripts/ux-snapshots.sh` renders them.
- [x] 4.4 Setup window "ready" copy names the layout keys; update its snapshot fixture; verify the snapshot.
- [x] 4.5 Docs: `docs/window-layout.md` (keys, table, edge cases), README section with at most five bullets and a picture of the settings page via `scripts/readme-images.sh`, `docs/architecture.md` modules and data flow, `docs/roadmap.md` (this change, `window-layout-drag`, `window-layout-assist`), design-system "Legend rows" pattern; verify links resolve and the README picture shows the page.

## 5. Integration checks

- [x] 5.1 `openspec validate window-layout --strict` and `scripts/test.sh` pass.
- [x] 5.2 **Live check** (needs Accessibility granted to AraUtils): extend `scripts/live-check.sh` with `layout`, driving the throwaway app's windows through every placement, back to before, minimise, a fixed-size window, the settings window and a quick ← ← ← burst; record frames against the planner's.
- [ ] 5.3 **Live, by hand:** ⌃⌥ keys in front of a text editor (no key delivered), with Rectangle or another holder of ⌃⌥ + arrows (warning), in an excepted app, from the switcher (grey ring, ⇧ with ⌃), on a hung app; measure `layout.arrange` against the ux.md budgets. Two screens if available; otherwise state that travel and ⇧ moves were seen only in tests.
- [x] 5.4 UX gate 3: screen review in `ux-review.md`.
- [x] 5.5 QA: run the `qa-review` skill and record the result in `qa.md`, saying plainly what was not seen.

## Workflow follow-up

- Archive the change after the screen review and QA are recorded.
