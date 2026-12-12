# Tasks

## 1. Core
- [x] 1.1 `SpaceLayout` and `WindowCensus`; tests for numbering, full-screen Spaces, several displays, windows on all desktops
- [x] 1.2 Catalog: Space ids on windows, layout event, entries kept when a window exists but got no answer; tests
- [x] 1.3 `WindowReconciler`; tests for moved, closed-in-memory, hidden, minimised and unknown windows
- [x] 1.4 `FocusRepair`; tests for wrong window, right window, not arrived yet, user clicked, third app
- [x] 1.5 Announcement text and thumbnail selection for windows elsewhere; tests

## 2. Platform
- [x] 2.1 `SpaceService` and private symbols; counts in `--diagnose`
- [x] 2.2 `AXScanner` looks up windows on other Spaces; `AXWindowSource` uses the census and resyncs
- [x] 2.3 `WindowFocuser` verifies and repairs

## 3. UI
- [x] 3.1 Desktop label, full and narrow; fixtures and snapshots in light and dark

## 4. Checks
- [x] 4.1 Tests and strict validation pass; census measured
- [x] 4.2 Gate 3 screen review in `ux-review.md`
- [x] 4.3 QA review in `qa.md`
