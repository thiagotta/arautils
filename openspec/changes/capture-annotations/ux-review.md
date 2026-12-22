# UX review: capture-annotations

## Plan review
Read ux.md, proposal, design, delta spec and tasks.

| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Major | A tool behind a held button is hidden: nobody finds Oval by looking. | Fixed: a shared button's help names the other tool and its key ("Box (R) — hold for Oval (O)"), and the menu indicator shows on the button. |
| 2 | Minor | Spotlight and Pixelate leave colour and size enabled, which may suggest they apply. | Kept on purpose (they restyle a selected mark, and apply to the next tool); noted in ux.md. |
| 3 | Minor | VoiceOver must reach the group menus. | Implementer: check the segment's menu opens from the accessibility action; record in the screen review. |
| 4 | Polish | Step numbers restart only by deleting all; a "reset" is not offered. | Left out: Undo and deletion cover it. |

Every state in the flow has a scenario; tasks hold the snapshot, the result tests, the live check with draw times, and docs. No Blocker or Major open.

## Screen review
Snapshots `editor-annotations` (light, dark) and the existing editor snapshots, at 900 × 480; live check on a full-screen capture.

| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Minor | Over a spotlight's dimming the highlighter looks olive, because it multiplies with the dimmed picture. It is still a mark over the picture, and text under it stays readable. | Kept: multiplying is what keeps text readable. |
| 2 | Minor | Pixelated blocks of the same colour merge, so a pixelated area over plain page shows fewer, larger shapes. | Expected of averaging. |
| 3 | Polish | Covers are now drawn under every other mark, so a box drawn before a cover stays visible over it. | Consistent with "hidden first, marks on top"; nothing hidden is revealed, since covers hide only the capture. |

What works: nine buttons fit at the new minimum of 900 points with the colour and size controls; shared buttons show their triangle and the tool last chosen; steps are legible in every colour (black numbers on yellow and white).

Budgets (live check, full-screen capture of 1470 × 956 points): spotlight and pixelate drags drew 43 times, median under 1 ms (the measure covers `draw()` only, not compositing); opening 148 ms against 150 ms.

Not verified: the hold-to-open menu of a shared button in the real window (keys and the button's picture were checked live, the menu only in code); VoiceOver; Increase Contrast.
