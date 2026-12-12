# UX: Setup says whether switching really works

## Flow
| Situation | Heading | Text | Action |
|---|---|---|---|
| Accessibility missing | Window switching is off | unchanged | Allow… |
| Shortcut refused | Window switching is off | macOS did not give AraUtils the shortcut ⌥⇥. Another app may be using it: quit that app, then try again. | Try Again |
| Working | AraUtils is ready | Hold ⌥ and press ⇥ to switch windows. | |

Below the permissions, only while another switcher known to use ⌥⇥ runs: **(its name) is running** — "It normally uses ⌥⇥ too, so both switchers could open." — button "Quit (its name)". The row disappears when the other switcher quits.

## Surface
The other switcher's row uses the permission row's layout with an orange `exclamationmark.triangle.fill`. Its button is plain, not blue: it is advice, not a missing step.

## When the window opens by itself
Also when the shortcut is refused at launch, because the app is useless then. Not for the other switcher alone: the user may have given it another shortcut.

## Copy in the menu
"Switcher is off: ⌥⇥ is not available"

## Alternatives considered
- **Taking the shortcut away from the other switcher** — hostile to an app the user chose to run.
- **Quitting the other switcher without asking** — same.
