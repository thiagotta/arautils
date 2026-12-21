# UX: Arrange windows with the keyboard

## Job
Someone working with several windows, often on several screens, wants to put the window in front where it belongs (a half, a quarter, the whole screen, the next screen) with one hand and without aiming.

## Moments that matter
1. **The first press lands.** One trigger + arrow puts the window exactly on the half or the whole screen, at once, with no panel in between.
2. **Pressing again goes on.** The same arrow carries the window across the shared edge to the next screen, which dragging and macOS' own tiling cannot do.
3. **The way back.** The opposite arrow, or ↓ from the full screen, gives the window back the size and place it had before.

The model is Windows' Win + arrow keys: one key to hold, the arrows to decide, repeated presses to go further. macOS has no single free key for it, so the default is **⌃⌥**.

## Flow
The window in front is the focused window of the app in front. Each press reads where that window is now (its *placement*) and moves it one step. With nothing shown on screen there is no state for the user to track except the window itself.

Placements: free (anywhere, any size), left or right half, one of four quarters, fill (the usable area of the screen: without menu bar and Dock).

| Now | ⌃⌥← | ⌃⌥→ | ⌃⌥↑ | ⌃⌥↓ |
|---|---|---|---|---|
| Free | Left half | Right half | Fill | Minimize |
| Fill | Left half | Right half | — | Back to before |
| Left half | Right half of the screen on the left ¹ | Back to before | Top-left quarter | Bottom-left quarter |
| Right half | Back to before | Left half of the screen on the right ¹ | Top-right quarter | Bottom-right quarter |
| Top-left quarter | Top-right quarter of the screen on the left ¹ | Top-right quarter | Fill | Left half |
| Top-right quarter | Top-left quarter | Top-left quarter of the screen on the right ¹ | Fill | Right half |
| Bottom-left quarter | Bottom-right quarter of the screen on the left ¹ | Bottom-right quarter | Left half | Minimize |
| Bottom-right quarter | Bottom-left quarter | Bottom-left quarter of the screen on the right ¹ | Right half | Minimize |

¹ Travel. The screens form a row from left to right; past the last one the window comes back on the first (with one screen: the other half of the same screen). This is how the window crosses an edge that another screen sits behind.

Pressing ← over and over walks the window across the screens as in Windows: left half, right half of the screen on the left, its old size there, left half of that screen, and so on.

"Back to before" is the size and place the window had before its first arrangement, kept until the window closes or AraUtils quits. On another screen than it was then, it keeps its size and its relative place there. Without anything remembered: two thirds of the usable area, centred.

| With ⇧ | Result |
|---|---|
| ⌃⌥⇧ ← → ↑ ↓ | To the screen in that direction. A half stays a half, fill stays fill, a free window keeps its relative place and size (shrunk to fit if needed). Nothing there: alert sound |

**In the switcher:** while the panel is visible, the same keys act on the selected window, with the switcher's hold modifier still down (⌥ + ⌃ + arrow = ⌃⌥ + arrow with the default keys). The tile stays, the ring turns grey as after any switcher action, so releasing ⌥ does not switch.

Unhappy paths
- **No window in front** (desktop, an app with no windows): alert sound.
- **Full-screen window, minimised tile, app without windows, window on another desktop that cannot be reached:** alert sound, nothing changes.
- **Window that cannot be resized** (some dialogs, fixed-size utilities): it moves only, aligned to the target's outer edge (left half → screen's left edge), centred on the other axis, kept inside the screen.
- **Window with a minimum size larger than the target:** it gets as close as it can, aligned the same way, and does not cross onto the next screen.
- **App resizes in steps** (terminals): the window is a few points short of the target. The next press still knows its placement.
- **App does not answer:** nothing moves; the next key, the switcher and other windows are not held up.
- **Another app already uses ⌃⌥ + an arrow** (e.g. Rectangle): AraUtils registers what it can and the settings page names the keys it could not get.
- **No Accessibility:** the keys are not taken at all, so they reach the app in front as before.
- **Screens rearranged or unplugged:** the next press uses the screens as they are now; a remembered frame that no longer fits is pulled inside the screen.

## Surface
No surface on the hot path: the window moving is the feedback. Nothing is drawn, no HUD, no sound on success.

**Settings: new utility "Window Layout" in the sidebar, one page "Keyboard"** (symbol `rectangle.split.2x1`). Standard grouped `Form`, fits without scrolling.

```
┌ Keyboard ─ Window Layout ─────────────────────────────────────┐
│ Arrange the window in front               [↺] [ ⌃⌥ Arrows ]   │
│ Hold these keys and press an arrow key.                       │
├───────────────────────────────────────────────────────────────┤
│ Left or right half, then on to the next screen      ⌃⌥ ←  →   │
│ Fill the screen, or the top quarter of a half       ⌃⌥ ↑      │
│ Back to before, minimize, or the bottom quarter     ⌃⌥ ↓      │
│ To the screen in that direction                     ⌃⌥⇧ Arrows│
│ In the switcher, the same keys arrange the selected window.   │
└───────────────────────────────────────────────────────────────┘
```

- Section 1: the shortcut field of the design system, in a new mode that records only modifiers: the user holds them and presses any arrow; the field shows "⌃⌥ Arrows". ↺ goes back to ⌃⌥, ✕ removes it (layout keys off). While recording, the field shows the modifiers as they go down, as today.
- Section 2, the legend: label in `type.body`, keys right-aligned in `secondaryLabelColor`, monospaced digits not needed. Keys follow the chosen modifiers. The last row is a caption in `type.caption`. When the keys are off, section 2 is replaced by one line in secondary colour: "Arranging windows with the keyboard is off."
- Problems follow the design system: a red symbol and text replace the second line of section 1; a warning (orange) for keys that another app holds.
- Both appearances, Increase Contrast, larger text: standard `Form` controls, nothing custom besides the existing shortcut field.

Tokens added to the design system: none. Pattern added: "Legend rows" under Settings window (label + keys in secondary colour).

## Input
| Input (default keys) | Result |
|---|---|
| ⌃⌥ ← → ↑ ↓ | See the flow table, on the window in front |
| ⌃⌥⇧ ← → ↑ ↓ | To the screen in that direction |
| Hold ⌥ (switcher open), ⌃ + arrow | Same, on the selected window; ring turns grey |
| Hold ⌥ (switcher open), ⌃⇧ + arrow | To another screen, on the selected window. ⇧ pressed while ⌃ is down does not step back |
| Held arrow | One step; no repeat |
| Quick presses (⌃⌥← ← ←) | Each press counts, from where the previous one put the window, even if the app has not finished moving it |

Keys are taken system-wide only while AraUtils has Accessibility and the layout keys are on; the app in front never sees them. Arrows are the same on every keyboard layout.

Rules for choosing the modifiers (refused with the reason shown):
- at least two of ⌃ ⌥ ⌘ (with one, arrows move the text cursor or switch desktops);
- no ⇧ (it is the screen modifier);
- not the same as, or contained in, the modifiers of a switcher shortcut (the switcher's own arrows move between rows);
- not used by macOS with an arrow (checked for each of the eight combinations).

VoiceOver: the settings page reads as standard controls; the legend rows read label then keys ("Control Option Left Arrow, Right Arrow"). The tile in the switcher gets no new custom actions in this change (VoiceOver users have the global keys).

## Motion
None of our own. Some apps animate their own resizing; AraUtils switches that off for the moment of the move where the app allows it, so the window jumps.

## Copy
| Where | Text |
|---|---|
| Sidebar | Window Layout › Keyboard |
| Row label | Arrange the window in front |
| Second line | Hold these keys and press an arrow key. |
| Field | ⌃⌥ Arrows · empty: Add Keys |
| ↺ help | Use ⌃⌥ Arrows again |
| ✕ help | Turn off arranging with the keyboard |
| Legend | Left or right half, then on to the next screen · Fill the screen, or the top quarter of a half · Back to before, minimize, or the bottom quarter · To the screen in that direction |
| Legend caption | In the switcher, the same keys arrange the selected window. |
| Off | Arranging windows with the keyboard is off. |
| Problem: one modifier | Use at least two of ⌃, ⌥ and ⌘. With one, arrow keys move the text cursor or switch desktops. |
| Problem: ⇧ | Leave out ⇧. It moves windows to another screen. |
| Problem: switcher | The switcher uses ⌥ with arrow keys to move between rows. (names the modifiers in question) |
| Problem: macOS | macOS uses ⌃← to switch desktops. (existing wording for macOS shortcuts) |
| Warning: other app | Another app already uses ⌃⌥← and ⌃⌥→. Quit it or choose other keys. |
| No permission (second line) | Works once AraUtils may use Accessibility. [Allow…] |
| Setup window, when ready (appended) | ⌃⌥ and an arrow key arrange the window in front. |

US spelling in the interface ("Minimize"), as elsewhere.

## Budgets
| Interaction | Target | Measured by |
|---|---|---|
| Key press → handler done on main thread | ≤ 1 ms, no IPC | `layout.arrange` signpost begin |
| Key press → window at its place (responsive app) | ≤ 50 ms | `layout.arrange` signpost end (last write accepted) |
| Summoning the switcher | unchanged (≤ 0.5 ms extra for 8 more session keys) | `switcher.trigger` |

## Alternatives considered
- **fn⌃ + arrows, macOS' own tiling keys** — taken by macOS 15+, and fn cannot be a Carbon hot key modifier. macOS' tiling also stops at shared edges, which is the reason for this feature.
- **⌃ + arrows** (closest to a single Windows key) — switches desktops in macOS.
- **⌥ or ⌘ + arrows** — move the text cursor in every text field.
- **⌃⌥⇧ + ↑ to stretch vertically, as Windows does** — moving to the screen above or below is more useful with stacked screens; vertical stretch is rare.
- **A HUD showing the new placement** — the window itself is the feedback; a HUD adds latency and noise.
- **Separate shortcuts per placement (Rectangle style)** — more keys to learn and record; the arrow model needs one setting and composes (halves → quarters → screens).
- **Repeat while held** — overshoots across screens; one press, one step is predictable.
- **Gaps between windows** — not in Windows or by default in macOS' tiling; a setting only if users ask (few settings).
