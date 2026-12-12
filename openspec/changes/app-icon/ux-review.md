# UX review: Macaw icons for the app and the menu bar

## Plan review — 2026-12-12
Reviewed: proposal.md, specs, design.md, tasks.md against ux.md, with the shapes drawn at real size.

| # | Severity | Finding | Why it matters | Resolution |
|---|---|---|---|---|
| 1 | Major | At 16 and 32 px macOS put the new icon on a grey plate, as it does with today's. | The macaw is a third smaller exactly where it is hardest to recognise | No pictures under 64 px in the file; scenario "Small"; task 3.5 checks the built app |
| 2 | Major | With the lines of the artwork the beak melts into the head on a Retina display. | Without a beak it is a head with a gear, not a macaw | Lines of 0.7 and 0.5 pt in ux.md |
| 3 | Major | No snapshot showed the app icon. | Could not be reviewed | Task 3.2 |
| 4 | Minor | Crossed out, the slash covers most of the eye. | Less of the bird is left, but the head and beak still are, and "off" must be the stronger message | Accepted; judge again on screen |
| 5 | Minor | On a standard display (18 px) the gear's teeth blur into a round eye. | Still a bird, no longer a gear | Accepted |
| 6 | Minor | Yellow lower beak on the cream background is 1.4:1. | Its lower edge is faint | Accepted: the user chose the colour, and the dark upper beak holds the shape |

Open after review: 4 to look at again in the screen review.

Changed while building: the icons are exported from the artwork instead of drawn in code (design.md, decision 1). Nothing a user sees is different.

## Screen review — 2026-12-12
Build: 1ec131c with this change uncommitted. Looked at: `menubar-off-on-*`, `app-icon-*`, `onboarding-all-granted-light`, and the built app's icon as macOS returns it at 128, 32 and 16 px.

| # | Severity | Screen | Finding | Resolution |
|---|---|---|---|---|
| 1 | — | App icon | Fills its shape at all three sizes, without the grey plate. At 16 px it is still a blue head, a yellow eye and a dark beak. | — |
| 2 | — | Menu bar | The beak stands apart from the head at real size, light and dark. | — |
| 3 | Minor | Menu bar, off | Most of the eye is under the slash (4 of the plan review). Head and beak remain, and "off" is unmistakable. | Accepted |

Verified live by the user: the icon in the real menu bar, normal and crossed out.

Not verified: the other menu bar appearance (light or dark), the icon with its menu open; Finder, Spotlight and About; Increase Contrast; a standard (1×) display.
