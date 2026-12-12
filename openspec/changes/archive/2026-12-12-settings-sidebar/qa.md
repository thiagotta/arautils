# QA: settings in a sidebar

## 2026-12-12 — independent review, then live check
| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Major | If AraUtils was hidden, its window could stay away when opened or coming back. | Shown again first; live check added |
| 2 | Minor | No short way from "switching is off" to the permission. | Button in the notice |
| 3 | Minor | Only the last permission button was followed. | Each on its own |
| 4 | Minor | Opening the settings again threw the user off their page when a shortcut conflicts. | Only when the window was closed |
| 5 | Minor | A recording went on after changing page without the mouse. | Ends with the page |
| 6 | Minor | The setup window could cover "Quit & Reopen" of macOS. | It does not come back for Screen Recording |
| 7 | Minor | W on the settings with an open panel up. | Refused |

## Seen in the real app (unlocked screen, `scripts/live-check.sh settings`)
Dock icon with the window and gone after; listed in the switcher; brought back by the switcher from behind another app and when hidden; the switcher appears while AraUtils is hidden; closed from the switcher; the window keeps its size on every page.

## Not seen
- Finding 1 through `show`, and a search while the settings are open behind another app: both are in the live check, but the screen was locked when it ran again, so only the first could be judged, and passed.
- Coming back after a real permission, the Dock click, ⌘⇥, About: need the user.
