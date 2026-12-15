# QA: Capture an area, a window or the screen

**Verdict:** Pass with gaps — capturing works on this Mac's built-in display, also over a full-screen app; VoiceOver, two displays and pasting into Mail and Slack have not been tried.
Build: e4130f1 plus the uncommitted capture-area work, running copy is this build: yes. 2026-12-14.

## Promises
| What the user expects | Evidence | Result |
|---|---|---|
| ⇧⌘2, drag, the area is on the clipboard | Live (live check: real overlay, events handed to it; exact pixels, pasted at 300 × 200 pt) | works |
| Space, click a window, only that window | Live (the user; live check: a covered window whole, no shadow) | works |
| ⇧⌘1 captures the screen I am on | Live (the user; live check 187 ms) | works |
| The screen stands still while I choose | Live (live check: frozen picture in 54 ms, dimmed) | works |
| My app stays in front, my keys do not leak | Live (live check: macOS sends no activation, menu bar stays; other keys and ⌘Q swallowed; keyboard goes back) | works |
| Escape gets me out at any point | Live (live check: Escape and right-click) / Simulated (machine tests at every state) | works |
| A crosshair while choosing an area | Live (live check, picture of the pointer) | works, after about 50 ms |
| A picture in the corner says where it went, and is not in the next capture | Live (live check, 5 of 5) | works |
| Saved as PNG where I chose, nothing overwritten | Live ("only saved": file written, clipboard untouched) / Simulated (names, folder fallback) | works |
| It never gets stuck | Simulated (3 s patience, interruptions) / Read (Interruptions watches displays, Spaces, sleep, lock) | not proven live |
| Without Screen Recording it tells me what to do | Simulated (snapshots of the settings and setup texts) | not proven live |
| Shortcuts can be changed, conflicts are refused | Simulated (recorder tests, settings snapshots) | not proven live |
| It works with VoiceOver | Read (label and announcements in the code) — the user chose not to test it for now | not proven |
| Works over a full-screen app | Live (the user) | works |
| Two displays, Shottr at the same time | None: no second display at hand | not proven |

## Findings
| # | Severity | What happens, and how to reproduce it | Expected | Resolution |
|---|---|---|---|---|
| 1 | Minor | Capture sessions left nothing in the log, so a report like "it did nothing" could not be traced. | Each session's start, outcome and problems are logged, as for the switcher. | Fixed: begin, delivery, interruption, failure and problems are logged (texts of notices private); seen in the log after a live check. |
| 2 | Minor | The pointer stayed an arrow over the overlay. | A crosshair. | Fixed: `SetsCursorInBackground` (optional private symbol) and pointer rects once the panel is key; live check now photographs it. |
| 3 | Minor | The crosshair comes about 50 ms after the shortcut. | At once. | Accepted, see ux-review.md. |

The crash report from 07:46 today is the snapshot renderer drawing switcher fixtures, before the capture build; not this change.

## Missing
- An area cannot be chosen by keyboard (accepted in the plan, follows in `capture-precision`).
- No way to see recent captures again (S11, `capture-history`).

## For the user to check
1. Turn on VoiceOver (⌘F5), press ⇧⌘2 → it reads "Capture area. Drag to select, Space to choose a window, Escape to cancel." Press Escape, ⌘F5 again to turn it off.
2. With two displays: ⇧⌘2 on each, drag → both freeze, the capture is sharp.
3. Paste a capture into Mail and Slack → same size as on screen.
