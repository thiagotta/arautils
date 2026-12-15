# UX review: window switcher polish

## Plan review — 2026-12-14
| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Major | Apps without windows in the list from the start would push windows to smaller tiles for everyone. | Off at first; a search finds them anyway |
| 2 | Major | Badges that arrive late could move things or be read as a window's state. | Nothing moves; on the app icon, not among the state badges |
| 3 | Major | A file let go over a tile by accident would open somewhere. | Only where the app opens such files, with + at the pointer |
| 4 | Minor | Window buttons on an app's tile make no sense. | Not shown; VoiceOver offers Hide and Quit only |
| 5 | Minor | ⌥ while dragging means "copy" to the Finder. | It is up again before the drop in the window; a drop on a tile opens and moves nothing |

## Screen review — 2026-12-14
Seen: badges with 5, 14 and 40 windows and without pictures; apps after windows, with and without pictures, under the pointer; a search that finds apps; the Windows page. Light and dark.

| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Major | Typing "m" selected Music, which has no window, before the Mail window: the name of an app without windows counted as a title. | It counts like any app's name, and the window wins; test added |
| 2 | Minor | A long badge text as a small dot says little. | Kept: the tile has no room, VoiceOver reads all of it |

Budgets: reading the Dock took 11–19 ms in the live check, in the background.
