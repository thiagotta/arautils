# QA: Arrange windows with the keyboard

**Verdict:** Pass with gaps. Arranging works on real windows through AraUtils' own Accessibility permission, but nobody has pressed the keys themselves yet, and only one screen was available.
Build: 571b245 + uncommitted window-layout changes; the running copy is this build (pid 29213). 2026-12-17.

## Promises
| What the user expects | Evidence | Result |
|---|---|---|
| ⌃⌥← / → put the window in front on a half | Live (`live-check.sh layout`, through the feature, without key presses): left and right halves of the test window, 6–7 ms | works, keys not proven |
| ↑ / ↓ make quarters, fill, go back, minimise | Live: top-left and bottom-right/left quarters, fill, back to before (twice), minimise a free window | works, keys not proven |
| Pressing again carries the window to the next screen, across shared edges | Simulated: every cell of the table, with 1–3 screens of different sizes, stacked and with a gap. Live, one screen: three quick ← end where the planner says | not proven with two screens |
| ⌃⌥⇧ + arrow to the screen in that direction | Simulated (neighbours, placements kept, relative frames). Live: refused with the alert sound when there is no screen | not proven with two screens |
| Back to before | Live (from fill, from the opposite half after four steps); Simulated on another screen | works on one screen |
| Fixed-size windows and AraUtils' own windows | Live: the test app's fixed window and an own window go against the outer edge, same size | works |
| Quick presses add up, no repeat | Live: three ← without waiting, 33 ms in all; repeat: Read (Carbon hot keys) | works; holding a key not tried |
| A key press costs the switcher and other apps nothing | Read: no app is asked on the main thread; WindowServer frame only. Live: answers in 1–9 ms | per-key main-thread time not measured with keys |
| The keys reach no app, and do not steal focus | Read: Carbon hot keys, no activation in the code path | not proven |
| In the switcher, the selected window | Simulated: coordinator tests (arranged, grey ring, release does not switch, refusal re-arms) | not proven live |
| Settings page: choose, refuse, reset, off, warnings | Simulated: recorder tests and snapshots of every state, light and dark | not proven live |
| Keys off without Accessibility, back when granted | Read: started and stopped with the switcher in `accessibilityChanged` | not proven live |
| Let go in excepted apps and while recording | Simulated: `LayoutShortcutsTests` | not proven live |

## Findings
| # | Severity | What happens, and how to reproduce it | Expected | Resolution |
|---|---|---|---|---|
| 1 | Minor | With another app holding some of the layout keys, nothing outside the Keyboard page says so. The setup window and the menu stay quiet. | Someone who never opens that page finds out only when a key does nothing. | Open: the page warns, as specified. A menu line is a possible follow-up if it happens in practice. |
| 2 | Minor | The layout keys work only while window switching runs. If the switcher's own shortcut cannot be registered, the layout keys are off too. | The page says "Works once window switching is on." | Accepted: the target window comes from the switcher's catalog. Documented in docs/window-layout.md and design.md. |
| 3 | Gap | Key presses, the switcher path and two screens were not seen. | | For the user, below. |

## Missing
- Nothing on screen confirms a refusal except the alert sound. That matches Windows and the "quiet" principle, but someone with sound off gets no feedback. Not specified; left as is.
- Stage Manager: halves ignore its strip of windows. Out of scope in the proposal.

## For the user to check
1. Put a text editor in front, then press ⌃⌥←, ⌃⌥↑, ⌃⌥↑, ⌃⌥↓. → Left half, top-left quarter, whole screen, back where it was. The text cursor does not move.
2. Hold ⌥, press ⇥, select another window, press ⌃→ and let go of ⌥. → The selected window takes the right half, and the window in front stays in front.
3. With a second screen, if you have one: ⌃⌥→ three times on a window. → Right half, left half of the other screen, then its old size there. Then ⌃⌥⇧← brings it back to the first screen.
4. Open Settings › Window Layout › Keyboard and record ⌥←. → Refused: "Use at least two of ⌃, ⌥ and ⌘…". Then ✕, and ⌃⌥← reaches the editor.
5. If you use Rectangle or a similar app, start it. → The page names the keys it holds.
