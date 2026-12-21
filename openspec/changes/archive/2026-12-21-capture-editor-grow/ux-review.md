# UX review: drawing past the edge

## Plan review — 2026-12-21
Reviewed: proposal.md, the capture-editor delta, design.md and tasks.md against ux.md.

| # | Severity | Finding | Why it matters | Resolution |
|---|---|---|---|---|
| 1 | Major | Re-centring after every growth would move the picture under the user. | Principle 2: nothing reflows under the pointer. | Fixed: the picture keeps its place while the frame fits (design 4, spec). |
| 2 | Major | Nothing said where the pointer stops counting. | A stroke could vanish off the window's edge with no sign. | Fixed: held at the window's inner margin; the stroke stays visible there. |
| 3 | Minor | Clear room looks like the window's background without a pattern. | The user would not see how big the result became. | Fixed: checkerboard, the convention for clear. |
| 4 | Minor | Deleting the mark keeps its room. | Could surprise. | Accepted: Undo and Crop remove it; noted in ux.md. |

Open after review: none that blocks. Reviewed by the session that wrote the plan.

## Screen review — 2026-12-21
Seen: snapshots `editor-grown`, `editor`, `editor-cropped`, light and dark; the live app, by the user.

| # | Severity | Finding | Why it matters | Resolution |
|---|---|---|---|---|
| 1 | Minor | Opening slowed to 141–179 ms once the canvas filled the window: its shadow was blurred on every drawing. | Opening budget 150 ms. | Fixed: the shadow is a Core Animation layer behind the canvas; 124–162 ms. |
| 2 | Minor | A full-screen capture opens with the window fitted to it, so there is no room past its edges until the window is made bigger. | The feature is hidden for that case. | Accepted: the user asked for the window as the limit; a margin at opening is a possible follow-up. |

Not verified: VoiceOver, Increase Contrast.
