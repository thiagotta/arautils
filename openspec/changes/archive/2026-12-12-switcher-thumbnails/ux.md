# UX: Thumbnails, pointer and key repeat

## Job
Someone with several similar windows open (three browser windows, two terminals) wants to pick the right one at a glance, by keyboard or by pointing at it.

## Moments that matter
1. **Recognise.** The right window is identifiable from its picture in under a second.
2. **First frame.** The panel is just as fast as before; pictures arrive without anything moving.
3. **Point and click.** Reaching for the pointer works the way the system switcher does.

## Flow
Extends the foundation flow; states are unchanged.

| State | New behaviour | Leaves by |
|---|---|---|
| Visible | Tiles show cached thumbnails at once; fresh captures replace them in place | (as before) · click a tile → commit that tile, Idle · click outside → Idle |
| Visible | Pointer movement over a tile selects it | |
| Visible | Holding ⇥ / ← / → repeats; ↑ / ↓ change row | |

Unhappy paths
- **Screen Recording not granted:** identical to the foundation build (icons). Nothing prompts.
- **Capture fails or window minimised:** last image if any, else icon. No error UI.
- **Pointer resting under the panel, or nudged by a stray touch:** ignored until it has travelled 12 pt, so a trackpad brush cannot steal the keyboard's selection.
- **Extreme aspect ratios:** tile width clamps to 1.0–2.2 × slot height; the image letterboxes inside the slot.

## Surface
- **Slot with thumbnail:** image scaled to fit (never cropped, never stretched), centred in the slot, corner radius 6, a hairline `separatorColor` outline so white windows do not dissolve into a light panel. The placeholder fill stays behind it and shows as letterboxing.
- **Slot without thumbnail:** as before (large icon).
- **Tile width:** `clamp(windowAspect, 1.0…2.2) × slotHeight + 16` when thumbnails are enabled; 1.5 × otherwise. Fixed for the life of the session.
- **Badges:** unchanged position; they sit above the thumbnail.
- **Pointer:** no separate hover style, because hover *is* selection. The cursor stays an arrow.
- **Onboarding:** second row, "Screen Recording", tagged "Optional".

Tokens added to the design system: thumbnail outline (hairline, `separatorColor`).

## Input
| Input | Result |
|---|---|
| Move pointer over a tile (after 12 pt of travel since the panel appeared) | Select it |
| Click a tile | Switch to it |
| Click outside the panel | Cancel (the click also reaches whatever was clicked) |
| Hold ⇥ / ⇧⇥ / ← / → | Repeat after the system key-repeat delay, at the system rate |
| ↑ / ↓ with ⌥ held | Nearest tile in the previous / next row; nothing at the edge |

## Motion
None. Thumbnails replace icons in a single frame, with no cross-fade: a fade on 30 tiles reads as flicker, and the content, not the transition, is what the user is waiting for.

## Copy
| Where | Text |
|---|---|
| Screen Recording row title | Screen Recording |
| Tag | Optional |
| Reason | Shows a picture of each window in the switcher. Without it you'll see app icons. |
| Note under reason (not granted) | Pictures appear the next time arautils starts after you allow this. |
| Row button | Open System Settings |
| Row status (granted) | Allowed |

## Budgets
| Interaction | Target | Measured by |
|---|---|---|
| Show delay elapsed → panel on screen (with cached thumbnails) | ≤ 16 ms | `switcher.present` |
| Applying one arriving thumbnail | ≤ 2 ms on the main thread | `switcher.thumbnail` |
| All visible thumbnails refreshed, 12 windows | ≤ 600 ms | log timestamps |
| Pointer move → selection | ≤ 4 ms | `switcher.select` |

## Alternatives considered
- **Wait for thumbnails before showing** — rejected: violates Instant.
- **Crop thumbnails to fill the slot** — rejected: cropping hides the part of the window people recognise (title bar, sidebar).
- **Separate hover highlight** — rejected: two highlights compete, and the system switcher treats hover as selection.
- **Swallow the click-outside** — deferred: needs an active event tap; passing it through matches Spotlight.
- **Uniform tiles with letterboxed thumbnails** — rejected: wastes space for wide windows and makes tall ones tiny.
