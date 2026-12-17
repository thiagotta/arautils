# UX review: acting on a capture from the corner

## Plan review — 2026-12-14
Reviewed: proposal.md, specs/capture-output, design.md and tasks.md against ux.md.

| # | Severity | Finding | Why it matters | Resolution |
|---|---|---|---|---|
| 1 | Major | Dropping into an app that takes only pictures was in ux.md but had no scenario. | Messages and chat apps are the main place a screenshot goes. | Fixed: scenario "Into a message". |
| 2 | Minor | Show in Finder for a file moved meanwhile was undefined. | A button that does nothing looks broken. | Fixed: the folder opens instead (ux.md, design decision 7). |
| 3 | Minor | The corner cannot be reached from the keyboard (principle 3). | Keyboard users get no buttons. | Accepted: every action has a keyboard path elsewhere (paste, the save setting, the folder); keys that work only for five seconds would take keys from the app in front. Look again with `capture-history`, which gives captures a place of their own. |
| 4 | Minor | Delete on a capture that was only copied, after something else was copied, does nothing visible but close. | The user may expect the clipboard emptied. | Accepted: emptying it would lose what they copied later, which matters more. Documented. |
| 5 | Minor | 5 s instead of 2 s means the corner is covered longer for those who only paste. | The guest principle. | Accepted: Close and the next capture remove it at once; checked again in use. |
| 6 | Polish | Clicking the picture does nothing. | It invites a click. | Accepted: kept for the editor (S5); the open hand says it can be dragged. |

Checked: every state and transition of the flow has a scenario; tasks cover snapshots for each set of buttons, both appearances, increased contrast, VoiceOver, latency in the live check, and the hand checks a live check cannot do (Mail, Messages).

Open after review: none that blocks.

This review was done by the session that wrote the plan, not by a second pair of eyes.

## Screen review — 2026-12-16
Snapshots: `notice-buttons-copied`, `-saved`, `-both`, `-tiny`, `-tall` (light and dark), and the confirmations without buttons. Seen in use by the user: the corner, a drag into Finder, and a drag through the window switcher (⌥⇥ during the drag).

| # | Severity | Screen | Finding | Why it matters | Resolution |
|---|---|---|---|---|---|
| 1 | Blocker | Drag from the corner | ⌥⇥ during the drag did nothing (seen by the user): AppKit's drag loop takes AraUtils' own hot key events while AraUtils is the drag source. | Dragging into a window through the switcher is a core journey. | Fixed: an event tap takes AraUtils' shortcuts during its own drags (design decision 9). Seen working by the user. |
| 2 | Major | Drag from the corner | The picture timed out during a slow drag, so a cancelled drag found it gone (live check). | The spec says it stays. | Fixed: the timer stops while dragging (decision 10). |
| 3 | — | Corner | Soft branding (app blue, icon) asked about by the user. | Principle 4: no branding inside working surfaces. | Not added: the hover fill already follows the user's accent colour; branding stays in the menu bar, app icon, settings and permission window. |
| 4 | Polish | `notice-buttons-tiny` | A tiny capture's panel is as wide as its buttons, with the line centred. | Wider than before for a few pixels. | Accepted: the panel must not change size on hover. |

### Measured
| Interaction | Target | Measured | How |
|---|---|---|---|
| Pointer enters → buttons | one or two frames | 9–30 ms, including delivery of the posted event | live check |
| Save from the corner → file | 100 ms | 58–79 ms | live check |
| Drop → file at the target | 300 ms | 64–67 ms | live check |
| Shortcut during the corner's own drag | delivered | 0–7 ms | live check |

### Verified live
Hover, the timer stopping and restarting, Save, Show in Finder replacing it, Delete to the Trash with the clipboard emptied, the front app staying active, a cancelled drag, a drop on a window of its own (live check); a drag into Finder and through the switcher (the user). Not seen: a drop into Mail or Messages, Show in Finder opening Finder, VoiceOver, Increase Contrast and Reduce Transparency live.
