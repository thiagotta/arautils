# Tasks

## 1. Project scaffold

- [x] 1.1 Create `Package.swift` with the seven targets and two test targets from `docs/architecture.md`; verify `swift build` succeeds
- [x] 1.2 Add `scripts/test.sh` (Swift Testing with Command Line Tools flags), `scripts/build-app.sh` (bundle + sign with `arautils-dev`, ad-hoc fallback) and `scripts/run.sh`; verify each runs cleanly
- [x] 1.3 Add `Resources/Info.plist` (`LSUIElement`, bundle id, minimum system 26.0), README, LICENSE and `.gitignore`; verify the built bundle launches

## 2. Shared foundations

- [x] 2.1 `AraCore`: `Modifiers`, `KeyCombo`, `Log`; unit tests for value semantics
- [x] 2.2 `AraDesign`: `Tokens` matching `docs/design/design-system.md`; verify values against the document
- [x] 2.3 `AraPlatform.PrivateSymbols`: run-time lookup of the private functions; verify each resolves on this machine via a `--diagnose` flag
- [x] 2.4 `AraPlatform.HotkeyCenter`: register/unregister Carbon hotkeys with pressed callbacks (live check pending: ⌥⇥ no longer reaches the front app, see ux-review.md)
- [x] 2.5 `AraPlatform.ModifierWatcher`: `flagsChanged` tap on its own thread, physical-state query, re-enable on disable and wake
- [x] 2.6 `AraPlatform.Permissions`: Accessibility status, prompt, settings deep link, change notifications

## 3. Window catalog (pure)

- [x] 3.1 `WindowAdmission` rules; unit tests for every scenario in `specs/window-catalog` (standard, palette, untitled dialog, small window)
- [x] 3.2 `WindowCatalog` events (app scanned, app gone, focused, hidden changed, seed order) and MRU ordering; unit tests for the ordering scenarios and for "no answer keeps windows"

## 4. Switcher session (pure)

- [x] 4.1 `SwitcherMachine`; unit tests for every scenario in `specs/switcher-session`, including quick tap, lost release, cancel then release, empty catalog, focus not on the first window, selected window closing
- [x] 4.2 `SwitcherCoordinator` with boundary protocols; unit tests with fakes that assert presenter, focuser and session-key calls for summon → cycle → commit and summon → cancel

## 5. Layout (pure)

- [x] 5.1 `TileLayout`; unit tests for single row, wrapping with centred rows, size-class step-down, overflow scrolling and the empty state size

## 6. System adapters

- [x] 6.1 `AXWindowSource`: app tracking, per-app observer, debounced off-main rescans with retry, focus signals, z-order seed (live check pending: opening, closing, minimising and retitling windows updates the catalog, see ux-review.md)
- [x] 6.2 `WindowFocuser`: the focus sequence with fallback (live check pending: another app's window, same-app window, minimised window, hidden app, see ux-review.md)
- [x] 6.3 `AppIconCache`: icons per pid, fetched off-main

## 7. Panel UI

- [x] 7.1 `SwitcherPanelController` implementing `SwitcherPresenting`: passive panel, glass or opaque background, pooled `TileView`s, selection, badges, scrolling, empty state
- [x] 7.2 Announce the selection to assistive technology on present and on every selection change; verify the announcement text in a unit test of the formatter
- [x] 7.3 Fixtures and `SnapshotRunner` (`--snapshots`); `scripts/ux-snapshots.sh` writes light/dark PNGs for 0, 1, 5, 14, 40 and 160 windows, long titles, and the onboarding window in both states

## 8. App shell and onboarding

- [x] 8.1 `AppDelegate` composition root: permission gate, then catalog, hotkeys and coordinator; teardown on revocation and quit
- [x] 8.2 `MenuBarController` with status line, Permissions…, About, Quit
- [x] 8.3 Onboarding window (live check pending: the row updates when the grant changes, see ux-review.md)
- [x] 8.4 Signposts for the four latency budgets in `ux.md`

## 9. Integration checks

- [x] 9.1 `scripts/test.sh` passes and `openspec validate switcher-foundation --strict` passes
- [x] 9.2 Gate 3 screen review recorded in `ux-review.md` with snapshots reviewed and live checks listed as verified or not verified

## Workflow follow-up

- Archive the change once the screen review has no open Blocker or Major finding.
