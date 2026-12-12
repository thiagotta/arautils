# UX review: settings in a sidebar

## Plan review — 2026-12-12
Reviewed: proposal.md, specs, design.md, tasks.md against ux.md, starting from the settings as they are.

| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Blocker | The settings window can be lost: not in the Dock, ⌘⇥ or ⌥⇥. | All three lead back while it is open |
| 2 | Major | One page of five subjects has to be scrolled; the one looked for may be below the edge. | A page per subject |
| 3 | Major | After allowing something the user does not see that it worked. | The window comes back with the new state |
| 4 | Major | "Comes back" must not steal the keyboard from someone still busy in System Settings. | Only when allowed, above without taking the keyboard |
| 5 | Major | With a Dock icon AraUtils can be hidden, and with it the switcher panel. | The panel cannot be hidden |
| 6 | Minor | The Dock icon goes with the window, which can look like quitting. | Said beside Quit AraUtils |
| 7 | Minor | Opening AraUtils with the setup window open would put the settings over it. | The open window comes forward |

## Screen review — 2026-12-12
Pictures of the real window (light, all pages) and of every page state, light and dark.

| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Minor | With many exceptions, "Add App…" was below the edge. | It comes first |
| 2 | Minor | Orange and red text was too faint in light mode (2.2:1, 3.3:1). | Text colour, with a coloured symbol |
| 3 | Minor | "See Permissions under General" was a detour. | A button in the notice; General shows what is missing |

No page scrolls with ordinary settings. Not seen: the real window in dark, and the sidebar with VoiceOver.
