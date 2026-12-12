# UX: Settings

## Job
"Make it fit how I work", once, and then forget it.

## Moments that matter
1. **Changing the shortcut** by pressing it, and knowing at once whether it will work.
2. **Coming back** after hiding the menu bar icon.

## Surface
One window, 480 pt wide, with toolbar tabs as in other Mac apps: **General** for AraUtils itself, then one tab per utility. Today that is **Window Switcher**; Screenshots will be next. Each tab is a grouped form and the window takes its height. Every change applies at once; there is no Save.

The window opens at General the first time and then where it was left. A warning about the shortcut, and "Change Shortcut…" in the setup window, open it at Window Switcher.

| Tab | Section | Row | Control | Default |
|---|---|---|---|---|
| General | | Start at login | Switch | Off |
| | | Show icon in the menu bar | Switch | On |
| Window Switcher | Shortcut | Switch windows | Shortcut field | ⌥⇥ |
| | Windows to Show | Minimized windows | Switch | On |
| | | Windows of hidden apps | Switch | On |
| | | Windows on other desktops — "Includes full-screen windows." | Switch | On |
| | Appearance | Size | Small / Medium / Large | Medium |
| | | Show windows after | No delay / 0.1 / 0.2 / 0.3 seconds | 0.1 seconds |

Footer of General: "Permissions…" and "Quit AraUtils", because the menu that has them can be hidden.

## Shortcut field
| State | Field | Text below |
|---|---|---|
| Resting | ⌥ ⇥ | "Hold ⌥ and press ⇥. Release ⌥ to switch." |
| Changed | ⌃ ⇥ and a reset button | The same, plus "Other apps no longer receive ⌃⇥." |
| Recording | "Press a shortcut", then the modifiers as they go down | "Press Escape to cancel." |
| Refused | Keeps recording | The reason, in red |

Reasons
- No modifier: "Include ⌘, ⌥ or ⌃. The switcher stays open while you hold it."
- With ⇧: "Leave out ⇧. It steps backwards in the switcher."
- A key with a job in the switcher: "W is already used inside the switcher."
- Used by macOS: "macOS already uses ⌘⇥."
- With ⇧ used by macOS: "macOS already uses ⇧⌘3.", because ⇧ steps backwards.
- ⌘ and a letter: "Most apps need ⌘C themselves. Add ⌥ or ⌃."
- Registration refused: "macOS did not accept ⌃⇥. Another app may be using it."

While recording, the current shortcut does not open the switcher and macOS keeps its own to itself, so both can be pressed. Clicking elsewhere, switching apps or closing the window cancels; ⌘W, ⌘Q and ⌘, keep their meaning. The new shortcut counts once its key is up, so it does not open the switcher at once.

Warnings below a shortcut in use, in orange
- macOS uses it too, which can be switched on later: says so, and where to switch it off. The settings window then also opens at launch, because the switcher may not.
- macOS uses one of the keys inside the switcher, such as ⌃← : "While the switcher is open, macOS may keep ⌃← for itself."

On a display too low for the window, the sections scroll and the footer stays.

## Unhappy paths
- **Login needs approval:** "Allow AraUtils under Login Items in System Settings." with an Open button. The switch shows what macOS says, not what was asked.
- **Icon hidden:** the row says "To get back here, open AraUtils again." The icon still appears while window switching is off, because that needs attention.
- **All lists off and nothing left:** the panel says "No windows to show".

## Keyboard and VoiceOver
All controls are reachable with Tab. ⌘W closes, ⌘Q quits, ⌘, opens settings from the setup window. The field is a button named "Shortcut, Option Tab"; refusals are announced.

## Motion
None of our own.

## Budget
Opening settings ≤ 200 ms. Summoning the switcher unchanged.

## Alternatives considered
- **One page** — fine for nine controls, but AraUtils will hold several utilities, and moving settings later would confuse. The user asked for categories.
- **A sidebar** — right for ten categories, heavy for two to four.
- **A slider for size and delay** — precise values nobody needs; three and four choices are quicker.
- **A list of ready-made shortcuts** — cannot cover keyboards we don't know.
