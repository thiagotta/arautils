# UX review: Windows on other Spaces

## Plan review — 2026-12-12
Reviewed: proposal.md, specs, design.md, tasks.md against ux.md.

| # | Severity | Finding | Why it matters | Resolution |
|---|---|---|---|---|
| 1 | Major | Nothing said what happens to open tiles when the Space changes mid-session. Today a window that leaves the current Space drops out of the catalog, so its tile would vanish under the selection. | Breaks Predictable: releasing ⌥ could switch to the wrong window. | Fixed: scenario added. Windows elsewhere stay in the catalog, so no tile is removed. |
| 2 | Major | An app that fails to describe a known window elsewhere would have removed it. | Windows flicker in and out of the list. | Fixed: design decision 2 keeps known windows that still exist. |
| 3 | Minor | Focus repair could take focus from another window of the same app chosen by keyboard (⌘`) within a second. | Surprising, though rare. | Changed after the QA review: it stops for good once the chosen window has had focus. |
| 4 | Minor | Windows on desktops not visited since launch may be missing at first. | The list looks incomplete. | Accepted: lookup by element id covers most apps; visiting the desktop covers the rest. |
| 5 | Polish | A "Desktop 2" label hides the top-right corner of the picture. | Little of use is there in most windows. | Accepted; judge again in the screen review. |

Open after review: none blocking.

## Screen review — 2026-12-12
Snapshots reviewed: switcher-spaces-fourteen (light, dark), -forty (light, dark), -icons (light).

| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Minor | No fixture showed the shortened label. | Fixed: a narrow tile with a state badge was added; it shows "12" and fits. |
| 2 | Polish | In the smallest tiles without a picture, "Desktop 2" comes within a point of the app icon. | Accepted: nothing overlaps, and shortening it there would make a lone "2" common. |

The label reads clearly on white, dark and tinted pictures and on the selected tile, and lines up with the state badge. It hides the top-right corner of the picture, which stays recognisable (finding 5 of the plan review).

### Budgets
| Interaction | Target | Measured |
|---|---|---|
| Space census | ≤ 10 ms, off the main thread | 6–9 ms; about 20–40 ms for the first one after launch (one Space, 17 windows) |
| Commit → window on another Space has focus | ≤ 1.5 s | not measured |

### Not verified live
Everything that needs Accessibility or a second desktop: which windows are found elsewhere, the slide and landing, and the label on real windows.
