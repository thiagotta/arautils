# UX review: Settings

## Plan review — 2026-12-12
| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Major | With the icon hidden, nothing led back to settings, permissions or Quit. | Fixed: opening AraUtils again shows settings, which has both in its footer, and the row says so. |
| 2 | Major | A hidden icon would also hide that switching is off. | Fixed: the icon appears while it is off. |
| 3 | Major | Saving ⌘⇥ would look accepted and never work, because macOS keeps it. | Fixed: refused with the reason. |
| 4 | Major | Pressing the current shortcut while recording would open the switcher. | Fixed: released while recording. |
| 5 | Minor | "Only this screen" and "only the active app" as global switches would be wrong half of the time. | Moved to `switcher-shortcuts`, per shortcut. |
| 6 | Minor | "No windows open" is untrue when the settings leave windows out. | Fixed: "No windows to show". |

Open after review: none blocking.

## Screen review — 2026-12-12
Looked at: all `settings-*`, `onboarding-no-shortcut`, `switcher-small-five`, `switcher-large-five`, `switcher-large-fourteen`, light and dark.

| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | — | Rows align, the field keeps its place between states, and reasons wrap without clipping. | — |
| 2 | Minor | "Allow AraUtils under Login Items" did not say that it isn't working yet, next to a switch that is on. | Text now starts with "Not active yet." |
| 3 | Minor | The snapshots draw switches without the accent colour, so on and off are told apart by the knob only. | Limit of offscreen rendering; standard controls in the app. |

Not seen: the window running.

### After the plan changed: tabs — 2026-12-12
The user pointed out that more utilities are coming, so one page would not last. Plan and screens changed to toolbar tabs.

Looked at: `window-settings-general`, `window-settings-switcher`, all `settings-general*` and `settings-switcher*`, light and dark.

| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | — | The window takes each page's height; the tabs stay in place. | — |
| 2 | Minor | Offscreen, the selected tab's glass is drawn as a white box in dark mode. | Limit of offscreen rendering; standard toolbar in the app. To be seen live. |
