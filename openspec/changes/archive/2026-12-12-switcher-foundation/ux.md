# UX: Window switcher foundation

## Job
Someone working across several windows wants to jump to another window, usually the one they just left, without taking their hands off the keyboard or thinking about it.

## Moments that matter
1. **Quick tap.** ⌥⇥ and release goes to the previous window with no UI at all. This is most uses.
2. **Summon and scan.** When held, the panel is complete in its first frame and the right tile is already selected.
3. **Commit.** Releasing ⌥ puts the chosen window in front, ready for typing, every time.

## Flow
| State | What the user sees | Leaves by |
|---|---|---|
| Idle | Nothing | ⌥⇥ / ⌥⇧⇥ → Pending |
| Pending (≤ 100 ms) | Nothing; selection already decided | ⌥ released → commit, Idle · delay elapses → Visible · Escape → Idle |
| Visible | Panel with tiles, one selected | ⇥ / ⇧⇥ / ← / → move selection · ⌥ released → commit, Idle · Escape → Idle |
| Visible, empty | Panel with "No windows open" | ⌥ released or Escape → Idle |

Unhappy paths
- **No windows:** empty state while held; release does nothing.
- **One window:** it is selected; commit is a no-op if it already has focus.
- **Too many windows:** tile size steps down (112 → 88 → 72 pt slot height), then the panel scrolls vertically with the selected tile kept in view.
- **Accessibility missing:** the shortcut is not registered at all, so ⌥⇥ behaves as it does without arautils; the menu bar item and onboarding window explain why.
- **Target app hung:** the app is still brought forward; the switcher stays usable.
- **Window closes during a session:** its tile is removed; selection moves to the nearest tile.

## Surface

**Panel** — HUD panel pattern from the design system. Liquid Glass (regular), radius 28, padding 16, system shadow. Centred in the visible frame of the screen with keyboard focus. Max 90% of visible width, 80% of visible height. Never key, never activates arautils.

**Tile** — radius 12, padding 8, gap between tiles 8.
- Slot (top): height 112 / 88 / 72 by size class; width 1.5 × height in this change (thumbnails will supply real aspect ratios later). Placeholder fill `labelColor` 6%, radius 6. App icon centred at 56% of slot height (rounded to 64 / 48 / 40).
- Label row (bottom, 20 pt high, 8 pt below the slot): app icon 16 pt, 6 pt gap, title in 12 pt medium, primary label colour, one line, tail truncation. Empty title → app name.
- Badges: slot top-leading corner, inset 6; 18 pt circle, `labelColor` 55% fill with a 10 pt bold white symbol: `minus` minimised, `eye.slash` app hidden, `arrow.up.left.and.arrow.down.right` full screen. At most one badge, in that priority.

**Selection** — accent fill at 22% over the whole tile plus a 2 pt accent ring (3 pt under Increase Contrast). Unselected tiles have no fill.

**Empty state** — panel 280 × 96, "No windows open" centred, 13 pt regular, secondary label colour.

**Appearances** — light and dark via system colours. Reduce Transparency: opaque `windowBackgroundColor`, hairline `separatorColor` border.

**Menu bar** — template symbol `rectangle.on.rectangle`; menu per the design system pattern.

**Onboarding window** — per the design system pattern, one Accessibility row.

Tokens added to the design system: all of the above are the initial tokens in `docs/design/design-system.md`.

## Input
| Input | Result |
|---|---|
| ⌥⇥ (idle) | Start session; select the 2nd window, or the 1st when focus is not on a listed window |
| ⌥⇧⇥ (idle) | Start session, select last window |
| ⇥ / → with ⌥ held | Select next, wrapping (→ also with ⇧ held) |
| ⇧⇥ / ← with ⌥ held | Select previous, wrapping (← also with ⇧ held) |
| Release ⌥ | Switch to selection |
| Escape (with ⌥ held) | Cancel; nothing changes |

Unhandled keys during a session pass through to the frontmost app; the session keys are captured only while a session is open. Tab, Escape and arrows are layout-independent, so no keyboard-layout handling is needed.

## Motion
None. The panel appears, updates and disappears in single frames. The 100 ms show delay is a deliberate threshold, not an animation, and is measured from the key press so a slow main thread shortens rather than extends it.

## Copy
| Where | Text |
|---|---|
| Empty state | No windows open |
| Menu status line | Switcher is off until Accessibility is allowed |
| Menu | Permissions… · About arautils · Quit arautils |
| Onboarding heading | Set up arautils |
| Onboarding intro | arautils needs your permission to see and switch between windows. |
| Accessibility row title | Accessibility |
| Accessibility row reason | Lets arautils list your open windows and bring the one you choose to the front. |
| Row button (not granted) | Open System Settings |
| Row status (granted) | Allowed |
| Onboarding footer (all granted) | You're set. Hold ⌥ and press ⇥ to switch windows. |
| Selection announcement | "<App>, <title>, <state if any>, <n> of <total>" |
| Badge accessibility labels | Minimized · Hidden · Full screen |

## Budgets
| Interaction | Target | Measured by |
|---|---|---|
| Key press → session decided (selection known) | ≤ 5 ms | signpost `switcher.trigger` |
| Show delay elapsed → panel on screen | ≤ 16 ms | signpost `switcher.present` |
| Selection step | ≤ 4 ms | signpost `switcher.select` |
| ⌥ release → focus sequence started | ≤ 10 ms | signpost `switcher.commit` |

## Alternatives considered
- **Make the panel key and read keys with a local monitor (AltTab's approach)** — rejected: taking key status changes the front app's focus appearance and needs re-keying logic. Session-scoped global hotkeys keep the panel completely passive.
- **Show instantly, no delay** — rejected: every quick tap would flash a panel the user does not need.
- **Icon-only tiles without a slot** — rejected: the grid would change shape when thumbnails arrive in the next change; using the slot now keeps muscle memory and layout stable.
- **Animate selection** — rejected by the Instant principle.
