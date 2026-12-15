# UX review: Hit the exact pixel

## Plan review — 2026-12-14
Reviewed: proposal.md, the three delta specs, design.md and tasks.md against ux.md.

| # | Severity | Finding | Why it matters | Resolution |
|---|---|---|---|---|
| 1 | Major | The spec remembered only areas "chosen by dragging", while ux.md lets areas be drawn by keys and adjusted. | A keyboard user's Capture Previous Area would take an older area, or none. | Fixed: the last area captured, however it was chosen (spec and ux.md). |
| 2 | Minor | A display whose resolution was lowered had no scenario, though ux.md names it. | Untested path. | Fixed: scenario "Smaller display". |
| 3 | Minor | The summon budget with the magnifier was not in a live check. | The magnifier is set up on the hot path. | Fixed: task 4.3 measures it. |
| 4 | Minor | Space while adjusting was not specified. | An undefined key in a swallowing overlay. | Fixed: it does nothing (ux.md). |
| 5 | Minor | Nothing on screen says Return captures while adjusting. | Someone who switched it on long ago may wonder. | Accepted: the setting's own text says it, VoiceOver announces it, and a double-click inside works as well. Look again in use. |
| 6 | Minor | By keyboard only the right and lower edges can be moved. | The left or top edge takes a move and a resize. | Accepted: two keys instead of one, and the handles cover the rest. |
| 7 | Polish | ⇧ and ⌥ differ from macOS' own screenshots. | Habit from ⌘⇧4. | Accepted and documented; the reasons are in ux.md. |

Open after review: none that blocks.

This review was done by the session that wrote the plan, not by a second pair of eyes.

## Screen review — 2026-12-14

Seen: every snapshot of the overlay (magnifier in each corner, beside the size label, while dragging, at 1x, light, dark and Increase Contrast; adjusting with handles, small and at the display edge), the settings pages and the new notice. Seen in use by the user on the real Mac: the magnifier, Space, ⇧ and ⌥ while dragging, selecting by keys, adjusting with handles, Return and double-click, and Capture Previous Area.

Measured in the live check (`scripts/live-check.sh capture precision`): frozen picture after 50 ms median with the magnifier, 54 ms without; an arrow key under 1 ms; Capture Previous Area to the clipboard in 103 ms.

| # | Severity | Finding | Why it matters | Resolution |
|---|---|---|---|---|
| 1 | Major | The magnifier showed the wrong pixels, smoothed into one another (`capture-magnifier-light.png`). | It is the tool for aiming at one pixel. | Fixed: each move draws the 15 × 15 pixels into a small bitmap without interpolation. Re-rendered: a sharp grid of the right pixels. |
| 2 | Major | Three shortcuts and two switches made the Capture page scroll (`window-settings-capture-light.png`). | The design system: one subject per page, no scrolling. | Fixed: Screenshots has two pages, Shortcuts and Capture, as the Window Switcher has. |
| 3 | Minor | macOS puts the pointer only on whole points, so on Retina the pointer moves every second arrow press. | Could look like a lost key. | Accepted: the selection, its size and the magnifier's frame move each press; recorded in design.md. |

Not verified: VoiceOver (the user does not use it), two displays (none connected), Reduce Transparency over the magnifier.

Open after review: none.
