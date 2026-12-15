# QA: capture precision

**Verdict:** Pass with gaps — everything promised was seen working on the real Mac; VoiceOver and a second display were not checked.
Build: on top of b2525ed, uncommitted; running copy is this build: yes. 2026-12-14.

## Promises
| What the user expects | Evidence | Result |
|---|---|---|
| See the pixels under the pointer while aiming | Live: the user; snapshots in each corner | works |
| The magnifier is not in the capture | Live check: capture equals the screen pixel for pixel | works |
| Overlay as quick as before | Live check: 50 ms median with it, 54 without | works |
| Nudge by a pixel with the arrow keys | Live check under 1 ms; the user | works; the pointer itself moves every second press on Retina |
| Choose an area by keyboard only | Live check: 20 × 11 pixels, both corners in; the user | works |
| Space moves, ⇧ squares, ⌥ from the centre while dragging | Live: the user; unit tests | works |
| Adjust before capturing, then Return or double-click | Live check and the user | works |
| Escape while adjusting goes back to choosing | Simulated: unit tests; the user saw Escape | works |
| The same area again from the menu or a shortcut | Live check 103 ms, no overlay; the user from the menu | works |
| Remembered after a restart | Simulated: settings round trip | not proven live |
| Previous area on a display that is gone | Simulated: unit tests; notice snapshot | not proven live (one display) |
| VoiceOver announces adjusting | Read | not proven |

## Findings
| # | Severity | What happens, and how to reproduce it | Expected | Resolution |
|---|---|---|---|---|
| 1 | Major | The magnifier smoothed and misplaced pixels | Sharp, the right pixels | Fixed and re-rendered |
| 2 | Major | The Capture settings page scrolled | Fits without scrolling | Split into two pages |
| 3 | Minor | On Retina the pointer moves only every second arrow press | — | macOS limit; recorded in design.md |
| 4 | Gap | Two displays, VoiceOver | — | Not checked |

## Missing
None found. Moving the left or top edge by keys takes a move and a resize (accepted in the plan review).

## For the user to check
Done: the user saw all of it working.
