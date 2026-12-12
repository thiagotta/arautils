# UX: Never be silently off

## Job
Someone who just opened AraUtils wants to know whether it is working and, if not, the one thing to do about it.

## Moments that matter
1. **Open.** Within a second of opening the app they know the switcher is off and why.
2. **Open again.** Double-clicking a menu bar app that is already running answers instead of doing nothing.
3. **Glance.** Later, the menu bar icon alone says whether it is on.

## Flow
| State | What the user sees | Leaves by |
|---|---|---|
| Opened, no Accessibility | Setup window in front on the current Space, "Window switching is off"; crossed-out icon | Allow in System Settings → Ready · close window → Off |
| Off | Crossed-out icon; menu's first line says why | Permissions… or opening the app again → setup window · allow → Ready |
| Ready | Normal icon. If the setup window is open it changes to "AraUtils is ready" | Revoked → Off (icon and menu; no window) |
| Opened, all allowed | Normal icon, no window | Opening the app again → setup window, "AraUtils is ready" |

Unhappy paths
- **Window buried while in System Settings:** it does not float above other windows, because it would cover the switch the user needs. Opening the app again brings it back.
- **Switched on but not applied:** macOS keeps a permission tied to the signature it was given to. A stale entry looks on and does nothing, so once the user has been to System Settings the row says how to replace it.
- **Screen Recording prompt:** the system prompt has its own button to System Settings. AraUtils opens nothing on top of it.
- **Permission revoked while running:** no window pops up; the user is most likely in System Settings doing it on purpose.

## Surface
- Setup window: as in the design system; only the heading and the line under it change with state. The separate "You're set" line goes, since the heading now says it.
- Menu bar icon: `rectangle.on.rectangle` when on, `rectangle.on.rectangle.slash` when off. Template image, so it follows the menu bar. No colour and no badge.

Tokens added to the design system: none.

## Input
Unchanged. ⌥⇥ still reaches the frontmost app while the switcher is off.

## Motion
None.

## Copy
| Where | Text |
|---|---|
| Heading, off | Window switching is off |
| Line under it, off | AraUtils needs your permission to see and switch between windows. It turns on as soon as you allow Accessibility. |
| Heading, on | AraUtils is ready |
| Line under it, on | Hold ⌥ and press ⇥ to switch windows. |
| Accessibility row note, after the button was used and it is still not allowed | Already switched on there? Select AraUtils, remove it with −, then allow it again. |
| Icon tooltip and VoiceOver, off | AraUtils: window switching is off |
| Icon tooltip and VoiceOver, on | AraUtils |

## Budgets
| Interaction | Target | Measured by |
|---|---|---|
| Launch → setup window in front | ≤ 1 s | window list after launch |

## Alternatives considered
- **System notification** — needs a permission of its own, so it would be silent for exactly the people who need it.
- **Always-on-top window** — covers System Settings while the user is trying to use it.
- **Alert at launch** — a second surface saying the same thing as the setup window.
- **Take ⌥⇥ while off and show the window** — would swallow a shortcut another app may be using.
