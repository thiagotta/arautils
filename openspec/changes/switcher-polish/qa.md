# QA: window switcher polish

**Verdict:** Pass with gaps — nothing is known to be broken, but dragging has never been seen with a real drag, and the final code has not been through the live check.
Build: working tree on 01a8302, 2026-12-14. Reviewed independently; the live check ran before the fixes below, then the screen was locked.

## Promises
| What the user expects | Evidence | Result |
|---|---|---|
| The Dock's badge shows on the app | Live: text read from the real Dock in 11–19 ms, before the reading was changed for two copies of an app. Simulated: drawing | Not seen together in the panel |
| It stays right while the switcher is open | Simulated | Not proven |
| An app is found after its last window closes, also from the switcher | Live with the test app, before the fix of 2. Simulated: in the same session | Not proven on the final code |
| Choosing it opens its window | Live with the test app, 71–76 ms | Works |
| A window with tabs is one tile: changed tab, minimised, hidden | Live with a test app with three tabs | Works; Finder and Safari not seen |
| Open the switcher during a drag, point, let go of ⌥, drop | Simulated: pointing selects | Not proven |
| Escape closes the switcher and the drag goes on | None | Not proven |
| Drop a file on a tile to open it | Simulated | Not proven |
| No new permission | Probed: the kind of a file is told by its name, the file is not touched | Not seen with files in protected folders |
| VoiceOver reads badges and apps | Simulated | Not proven |

## Findings
| # | Severity | What happened | Resolution |
|---|---|---|---|
| 1 | Major | A minimised window with three tabs was three tiles (found by the live check). | `tabsBehind`; seen fixed |
| 2 | Major | An app counted as one without windows after an answer with parts missing, and was said to have "no open windows". | Scans say whether they are complete; the wording claims nothing; tests |
| 3 | Major | Pointing at the panel with a file read that file, which can make macOS ask for access. | Only the name is used; test with files that do not exist |
| 4 | Major | After closing an app's last window in the switcher, a search did not find the app. | Found apps follow the catalog; test |
| 5 | Minor | With a shortcut using ⌃, dropping on a tile never worked. | Any operation but a move; test |
| 6 | Minor | Of two windows of one size in a hidden app, a floating one was taken for a tab. | Floating windows are known; test |
| 7 | Minor | A drop just after tiles closed up reached the wrong app. | Ignored like a click; test |
| 8 | Minor | Badges were read only once per session. | Every 2 seconds; test |
| 9 | Minor | A quick ⌥⇥ in an app without windows, with nothing else open, opened a window in it. | Nothing happens; test |
| 10 | Minor | An app found by a search did not show that it had been hidden. | Updated; test |
| 11 | Minor | Two running copies of an app both got the badge. | Neither does. Choosing one may still reach the other, as with the Dock |
| 12 | Minor | VoiceOver said "Badge 1,204". | "1,204 new items"; test |
| 13 | Gap | Live check: "The app in front stays the active one" failed in two of two full runs, since the test app is brought to the front and quits just before. Suspected: macOS then made the checking process active. | The check runs earlier now and names the app in front; **not run since** |

## Missing
A preview of the selected window and a trackpad gesture were on the roadmap for this change and were left out; see the proposal.

## For the user to check
1. Drag a file from Downloads, hold ⌥, press ⇥ and point at the tiles. → No question from macOS.
2. Point at a Mail or Finder window and let go of ⌥. → It comes forward, the file is still at the pointer. Again with Escape.
3. Drop a picture on a tile of Preview, then on one of Calculator. → + and it opens; no + and nothing happens.
4. With an unread message, open the switcher. → The Dock's number is on the first Mail tile only.
5. Close the last window of Notes, open the switcher, press S, type "notes", Return. → Notes comes forward with a window.
