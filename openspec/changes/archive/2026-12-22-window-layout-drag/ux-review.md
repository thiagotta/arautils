# UX review: window-layout-drag

## Plan review
Read ux.md, proposal, design, delta spec and tasks.

| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Major | Nothing in use tells the user that ⇧ shows zones; a hidden gesture is found only by reading. | Fixed: the switch on the Window Layout page names ⇧ and its caption explains the zones; docs/window-layout.md and README say it. |
| 2 | Major | A listen-only tap that does work per drag event could make every drag on the Mac lag. | Fixed in design: the tap never blocks; per event the main thread only compares, and reads a frame at most every 40 ms until the window moves. Budget and measurement in tasks 3.2. |
| 3 | Minor | The page is called "Keyboard" but now also holds a pointer feature. | Left: one switch; a section titled "Dragging" separates it. |
| 4 | Minor | On a very wide display a fifth is large: the half zones start far from the edge. | Accepted: large targets are easier to hit; nothing is shown in the middle three fifths. |
| 5 | Polish | Bottom edge has no zone. | Left: ⌃⌥↓ covers minimizing and the bottom quarters are in the corners. |

Every state has a scenario (preview, drop, ⇧ released, text selection, off). No Blocker or Major open.

## Screen review
Snapshots `drop-zone` and `settings-layout` (light, dark); the preview seen live in the drop-zone live check on one screen.

| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Minor | Snapshots draw the switch "on" in grey, as an inactive window does, so the README picture may read as off. | Kept: it is how macOS draws it in a window in the background. |
| 2 | Polish | The preview's corner radius (12) is smaller than a macOS 26 window's. | Kept: a smaller radius reads as a target, not as a second window. |

What works: the accent fill keeps the wallpaper and windows behind visible in both appearances; the Dragging section sits apart from the keys and says what ⇧ does.

Budgets (live check, own window dragged with posted events): 32 drag events, median 0.01 ms, slowest 3.9 ms on the main thread (after creating the panel ahead of the first drag; 9.6 ms before); let go to arranged within the check's 10 ms polling.

Not verified: Increase Contrast (3-point edge, read in code); two screens and a shared edge (one screen here); a real person's drag of another app's window with ⇧ (the check drags its own window).
