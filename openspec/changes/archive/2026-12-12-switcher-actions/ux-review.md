# UX review: Act on windows from the switcher

## Plan review — 2026-12-12
| # | Severity | Finding | Why it matters | Resolution |
|---|---|---|---|---|
| 1 | Major | With "release switches" unchanged, minimising a window and letting go would restore it at once. | The action would appear not to work. | Fixed in the design: release switches only when the ring is in the accent colour. |
| 2 | Major | After a tile goes, the next one slides under the pointer, so a double click on a close button could close two windows. | Loses work. | Fixed: controls go and the dead zone starts again; scenario added. |
| 3 | Minor | A second W while the window is still closing would be sent to it again. | Could press a button in the app's question. | Fixed: ignored while the first is under way; scenario added. |
| 4 | Minor | Hide and quit have no button. | Pointer is not complete. | Accepted: five targets do not fit on small tiles. VoiceOver has all five. |
| 5 | Minor | Q is next to ⇥. | A slip could quit an app. | Accepted: same as ⌘⇥, and apps ask about unsaved work. Revisit if it happens in use. |

Open after review: none blocking.

## Screen review — 2026-12-12
Looked at: `switcher-controls-five`, `switcher-controls-spaces-five`, `switcher-acted-five`, light and dark.

| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | — | Controls are legible on light, dark and icon-only slots; order and colours match window buttons. | — |
| 2 | — | On the narrowest tile the desktop label shortens to its number and fits beside the controls. | — |
| 3 | — | The grey ring is clearly different from the accent ring in both appearances. | — |
| 4 | Minor | 18 pt targets are small. | Accepted: gaps between buttons count as the nearest button, and a miss only switches. |

Not seen: the controls and the grey ring in the running switcher.
