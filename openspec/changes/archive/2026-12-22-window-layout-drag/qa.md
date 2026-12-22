# QA: window-layout-drag

**Verdict:** Pass with gaps — ⇧-dragging a window shows the zone and arranges it, in a live check and by the user's own hand on Finder; two screens were not seen.
Build: 8ff3244 plus this change's uncommitted sources, debug build; the live check ran in the build under test with AraUtils' own Accessibility. 2026-12-21.

## Promises
| What the user expects | Evidence | Result |
|---|---|---|
| ⇧ while dragging shows where the window goes | Live (posted drag of an own window: preview shown, gone after) | works |
| Letting go puts it there: half, quarter | Live (left half, top-right quarter) | works |
| The way back returns the frame from before the drag | Live (⌃⌥→ from the left half) | works |
| Without ⇧ nothing changes | Live (drag to the right edge: no preview, window where dropped) | works |
| ⇧ let go before the button: dropped as usual | Simulated (WindowDrag test) | not proven live |
| ⇧-selecting text shows nothing | Live (user, 2026-12-22); Simulated | works |
| Works at a shared edge of two screens | Simulated (zones on both sides of the edge) | not proven: one screen |
| Other apps' windows | Live (user dragged a Finder window, 2026-12-22) | works |
| Off in settings: nothing | Read; snapshot of the switch | not proven live |
| Drags elsewhere stay smooth | Live: under 4 ms per event, listen-only tap | works |
| Layout keys unchanged | Live: the whole layout check passes; 562 unit tests | works |

## Findings
| # | Severity | What happens, and how to reproduce it | Expected | Resolution |
|---|---|---|---|---|
| 1 | Major | The spec said ⌃⌥↓ returns a window dropped on a half; on a half ↓ makes the bottom quarter. | The keys' own way back | Fixed: spec, brief and check use the opposite arrow (or ↓ from fill). |
| 2 | Minor | The first drag paid 9.6 ms for creating the preview panel. | Under one frame, less is better | Fixed: the panel is made when the tap starts; slowest 3.9 ms. |

## Missing
None found beyond the gaps.

## For the user to check
1. Drag a Finder or Safari window by its title bar, then hold ⇧ and move to the left edge, a corner and the top → a blue frame for the half, the quarter and the whole screen; let go in a corner → the window takes that quarter.
2. Press ⌃⌥ with the opposite arrow after dropping on a half → the window is back where it was before the drag.
3. ⇧-drag to select text in a document; drag a window without ⇧ to an edge → no blue frame.
4. Window Layout › Keyboard › Dragging: turn the switch off and ⇧-drag → no frame.

## User check
2026-12-22: the user ran the steps by hand and reported that both features work. Two screens remain unseen (one screen available).
