# QA: window switcher polish

**Verdict:** Pass with gaps — the problems with Escape during a drag that the user found are fixed, seen fixed through the running app and confirmed by the user; the panel staying on screen (17, now Minor) is not understood, is logged, and is taken away if it comes back while closed. One live check failed once without an explanation (14).
Build: working tree on 01a8302, 2026-12-14. Reviewed independently. The live check was repeated after the fixes below, on the switcher's code of af9b604.

## Promises
| What the user expects | Evidence | Result |
|---|---|---|
| The Dock's badge shows on the app | Live: text read from the real Dock in 17–18 ms. Simulated: drawing | Not seen together in the panel |
| It stays right while the switcher is open | Simulated | Not proven |
| An app is found after its last window closes, also from the switcher | Live with the test app. Simulated: in the same session | Works; within one session not seen |
| Choosing it opens its window | Live with the test app, 62–111 ms | Works |
| A window with tabs is one tile: changed tab, minimised, hidden | Live with a test app with three tabs | Works, except once (14); Finder and Safari not seen |
| Open the switcher during a drag, point, let go of ⌥, drop | User: switching works. Live, simulated drag: pointing selects, also over icons | Works, apart from 17 |
| Escape closes the switcher and cancels the drag | User: works. Live through the running app, four times: the drag ends, the panel goes | Works |
| Escape in the window the switcher brought forward cancels the drag | Live through the running app: cancelled, the window it came from in front again. User: works | Works |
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
| 13 | Gap | Live check: "The app in front stays the active one" failed every time. | The check was wrong. While a panel has the keyboard, AppKit calls its app active inside that app, also for a bare panel without our code. For macOS the app in front stayed active and kept the menu bar. The check asks macOS now, and passes |
| 14 | Minor, open | Live check: after changing tabs, the list was not just the new tab. Once, in the first of two full runs on the final code; the next step found the new tab, and minimising put it right. | Not explained. Not seen again in 12 calm changes, 25 quick bursts, 20 with constant scanning, 30 under heavy load and one more full run. The check now prints what was listed. Opening the switcher scans again, so a wrong tile should not last |

| 15 | Major | User: after ⌥⇥ during a drag, Escape could not cancel the drag; the file had to be dropped somewhere. | With ⌥ held, Escape is the switcher's hot key and never reached the dragging app. That app now gets an Escape of its own, which cancels the drag even when it is not in front (seen live). Live check `drag` |
| 16 | Major | Live check: over a tile's icon or picture, the switcher stopped following a drag, and a drop there did nothing. | Image views take part in drags by default. Nothing in the panel does now but the panel and the search field; test, and live check `drag` |
| 17 | Minor, open | User: three times, after a drag, the switcher stayed on screen with grey tiles until ⌥⇥ was pressed again, once right after Escape. Not seen again in the user's tries with the new logging. | Not reproduced in fourteen simulated drags, five of them through the running app. The check after closing did not log, so either the session never ended or AppKit still had the panel. Sessions now log how they begin and end, both views of ⌥, each time the panel is shown, each time it comes on or goes off screen, and drags over it. If it comes on screen while closed, it is logged as an error and taken away. Lowered to Minor with the user when archiving: that case can no longer stay, and the cause is still unknown |
| 18 | Major | User: after letting go of ⌥ over another app during a drag, Escape did not cancel the drag. | Until the button goes up, Escape is AraUtils' and cancels the drag, bringing back its window. Live check `drag real handover` |
| 19 | Major | Live check: after the hand-over, Escape went to the app just brought forward, not to the one dragging. | Bringing a window forward looks like a click to the event tap; the drag's app is noted when the session begins |
## Missing
A preview of the selected window and a trackpad gesture were on the roadmap for this change and were left out; see the proposal.

## For the user to check
1. Drag a file from the Finder, hold ⌥, press ⇥, point at tiles, also at their icons. → The selection follows.
2. Press Escape with ⌥ still held. → The switcher goes and the drag is cancelled.
3. Again, let go of ⌥ over a Mail window, then press Escape. → The drag is cancelled and the Finder window is in front.
4. Drop a picture on a tile of Preview. → It opens.
5. If the switcher stays on screen again, note the time. → The log of AraUtils says how that session ended.
