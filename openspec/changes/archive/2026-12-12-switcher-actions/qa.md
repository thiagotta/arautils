# QA: Act on windows from the switcher — 2026-12-12

Reviewed twice by an independent agent that read the code without the author's conclusions.

## Promises
| Promise | Evidence | Result |
|---|---|---|
| Minimise, restore, hide, show, close and quit do what they say | Probed: `scripts/live-check.sh`, real adapters and permissions on a throwaway app | works |
| An app can ask about unsaved changes, and the window stays | Probed | works |
| Refuses what a window cannot do | Probed: no close button, no full screen | works |
| The app in front stays in front | Probed | works |
| Entering and leaving full screen | None | not proven |
| A second press or click spares the next window | Simulated: coordinator and pointer tests | not proven live |
| Releasing ⌥ after an action does not switch | Simulated | not proven live |
| W M F H Q with ⌥ held, also with ⌘ | Read | not proven |
| Keys follow the layout | Read | not proven |
| Hover buttons and middle click | Simulated | not proven live |
| A second click does not go through to the app behind a shrunken panel | Probed: macOS reports that a clear panel takes clicks | not proven in the app |

## Findings
| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Blocker | A repeated middle click closed the neighbour. | Fixed; pointer tests |
| 2 | Blocker | A second Q or W right after a tile went hit the next app. | Fixed: 0.3 s pause; tests |
| 3 | Major | Double-clicking a close button switched, or clicked through to the app behind. | Fixed: clicks ignored, clear shield; tests for the first half |
| 4 | Major | Release did nothing when going back to the first window after an action. | Fixed; test |
| 5 | Major | H twice reported a false failure; patience running out undid a later action. | Fixed: numbered requests; tests |
| 6 | Major | Brushing the trackpad moved the selection just before a key. | Fixed: keyboard selection starts a new dead zone |
| 7 | Minor | A slow close armed the neighbour. | Fixed; test |
| 8 | Minor | Quitting could leave the ring grey while a window asks. | Fixed; test |
| 9 | Minor | Q right after W was dropped. | Fixed; test |
| 10 | Minor | ⇥ repeat went on after an action. | Fixed |
| 11 | Minor | A layout change could go unnoticed. | Fixed: the layout is identified at each session |
| 12 | Minor | The panel could jump to another display, or stay on an unplugged one. | Fixed |
| 13 | Minor | ⌘W with ⌥ held reached the app in front as ⌥⌘W. | Fixed: captured |
| 14 | Minor | A deliberate click on another tile right after a close was dropped. | Fixed: moving the pointer on purpose ends the wait |

## To try in the real app
1. Hold ⌥, ⇥ to a window you don't need, press W; then M on another, and release. Nothing should come back.
2. Press F on a window, then F again.
3. Double-click the close button of the first tile in a single row. One window closes, and nothing behind is clicked.
4. Switch the keyboard layout while AraUtils runs, then press the key labelled W.

## Verdict
Pass with gaps: nothing known to be broken; the keys, the pointer and full screen have not been seen working in the switcher.
