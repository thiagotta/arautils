# UX: Macaw icons for the app and the menu bar

## Job
"Find AraUtils at a glance in the menu bar or in a list of apps, and see whether switching is on."

## Moments that matter
1. Glance at the menu bar: which one is AraUtils, and is it on?
2. Find the app in Finder, Spotlight or the permission lists of System Settings.

## Flow
| State | Menu bar | Leaves by |
|---|---|---|
| Switcher on | Macaw head | Accessibility revoked, shortcut unavailable |
| Switcher off | Macaw head, crossed out | Switcher starts |
| Icon hidden in settings | Nothing while on; crossed-out head while off | As today |

Other notices (shortcuts off in an app, a shortcut not available) stay in the menu, as today.

## Surface: menu bar icon
- Canvas 18 × 18 pt, centred in a square item. The head is 16.6 × 16.2 pt, the crossed-out version 17 × 17 pt. Head and canvas are the same in both states.
- One colour, as a template image. The gear is cut out; its hub is the eye.
- Line between head and beak 0.7 pt, line between the two halves of the beak 0.5 pt. In the artwork both are 0.35 pt, which turns grey on a Retina display.
- Slash from top left to bottom right like the system's own, 1.4 pt thick, with 1.1 pt of space on each side.

## Surface: app icon
- 824 × 824 body on a 1024 canvas, corner radius 186, the soft shadow of the current icon.
- Head `#2748C4`, gear and lower beak `#FFC531`, pupil `#151A33`, upper beak `#262A35`, background `#F6EFDD`. Head and upper beak run off the top edge.
- Contrast: gear on head 4.7:1, pupil on gear 10.8:1, upper beak on background 12.5:1, head on background 6.5:1. Two pairs are weak: upper beak on head 1.9:1 and lower beak on background 1.4:1. The dark beak still reads against the gear and the background, and the lower beak against the upper one (9.1:1).

Tokens added to the design system: none. The macaw is described there as a pattern.

## Input, motion
Unchanged. The icon changes at once, without animation.

## Copy
Unchanged: "AraUtils" and "AraUtils: window switching is off".

## Budgets
None on the hot path: the icon changes only when the switcher starts or stops.

## Compared at real size (36 and 18 px for the menu bar, 64, 32 and 16 px for the app)
- **Lines of the artwork, unchanged.** The beak melts into the head. Lost.
- **0.7 and 0.5 pt lines. Chosen.** The beak stands apart on Retina and the lower beak is still its own shape, as in the drawing the user picked.
- **Both halves of the beak merged.** Slightly cleaner on a standard display, but a different bird from the one picked.
- **Head without the eye, or only gear and beak.** Tried with the user, who chose the head with the eye.
- **App icon file with its own 16 and 32 px pictures.** macOS puts them on a grey plate. Without them it scales the 64 px picture and leaves the plate out.
