# UX review: Search windows and browser tabs

## Plan review — 2026-12-12
| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Blocker | Letters typed while ⌥ is still down would be "©" and "ß", and with ⌘ they would be commands. | The modifier is removed from key events until it is let go; scenario added |
| 2 | Blocker | ⌘Q out of habit would quit AraUtils while it has the keyboard. | Other ⌘ combinations are swallowed |
| 3 | Major | Asking for permission in the middle of a search would put a system dialog over the panel. | A line offers it; clicking closes the switcher first |
| 4 | Major | Tabs arriving late could move the selection just before Return. | The selection stays; they are added below |
| 5 | Major | Nobody would find S. | Menu item, and the page about the switcher |
| 6 | Major | A grid that is centred again with each letter jumps. | Top edge, width and tile size stay; tiles start at the left once there is text |
| 7 | Minor | The active tab would be listed twice, as window and as tab. | Left out of the tabs when its window is listed |
| 8 | Minor | S can no longer be part of the switcher's own shortcuts. | Refused when recording, like the other action keys |

## Screen review — 2026-12-12 (snapshots, light and dark)
| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Major | A long title could hide the very word that was looked for ("Directions to th…" for "airport"). | The text starts shortly before the match |
| 2 | Major | The permission line was cut off ("are not includ…"). | Takes its full width |
| 3 | Minor | A tab without a title showed its address twice. | One line |
| 4 | Minor | A refused browser took three lines in the settings. | Shorter text and button |

Not seen yet: glass behind the field, the caret, the panel over real windows.
