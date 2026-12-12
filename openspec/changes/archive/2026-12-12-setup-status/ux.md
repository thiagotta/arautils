# UX: Setup says whether switching really works

## Flow
| Situation | Heading | Text | Action |
|---|---|---|---|
| Accessibility missing | Window switching is off | unchanged | Allow… |
| Shortcut refused | Window switching is off | macOS did not give AraUtils the shortcut ⌥⇥. Another app may be using it: quit that app, then try again. | Try Again |
| Working | AraUtils is ready | Hold ⌥ and press ⇥ to switch windows. | |

Below the permissions, only while AltTab runs: **AltTab is running** — "It normally uses ⌥⇥ too, so both switchers could open." — button "Quit AltTab". The row disappears when AltTab quits.

## Surface
The AltTab row uses the permission row's layout with an orange `exclamationmark.triangle.fill`. Its button is plain, not blue: it is advice, not a missing step.

## When the window opens by itself
Also when the shortcut is refused at launch, because the app is useless then. Not for AltTab alone: the user may have given it another shortcut.

## Copy in the menu
"Switcher is off: ⌥⇥ is not available"

## Alternatives considered
- **Taking the shortcut away from AltTab** — hostile to an app the user chose to run.
- **Quitting AltTab without asking** — same.
