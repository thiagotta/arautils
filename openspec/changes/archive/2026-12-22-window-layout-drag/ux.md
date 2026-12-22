# UX: arranging a window by dragging it

**Job:** put a window on a half, a quarter or the whole of any screen with the pointer, as fast as with the layout keys, also at an edge two screens share.

**Moments:** while dragging, holding ⇧ shows where the window will land; letting go puts it there; letting go of ⇧ first leaves the drag as macOS does it.

## Why ⇧
macOS 26 already tiles when a window is dragged with ⌥ held or onto a screen edge; ⌃ turns the click into a right-click, and ⌘ drags a window without bringing it forward. ⇧ does nothing to a window drag, and AraUtils only reacts once the window itself is moving, so ⇧-dragging to select text is untouched.

## Zones
On the screen under the pointer, by where the pointer is (screen's whole frame, in shares of its width and height):

| Pointer in | Window goes to |
|---|---|
| a corner: outer 20 % across and outer 20 % down | that quarter |
| left or right 20 %, not a corner | that half |
| top 20 %, not a corner | the whole usable area |
| anywhere else | nowhere: the drag stays free |

The frames are those of the layout keys: the usable area, without the menu bar and Dock. Because the zone follows the pointer's screen, the right half of the left screen and the left half of the right screen both work at their shared edge.

## Flow
| State | What the user sees | Next |
|---|---|---|
| Dragging, ⇧ not held | macOS's own drag | ⇧ pressed → zones |
| ⇧ held, window moving, pointer in a zone | a preview of the frame: accent fill at 20 % with a 2-point accent edge, corner radius `Tokens.Radius.tile`, over the screen, under nothing the user needs | move → preview follows; let go → arranged |
| ⇧ held, pointer outside every zone | no preview | — |
| ⇧ released before letting go | preview gone | let go → stays where dropped |
| Let go in a zone | the window jumps to the frame; going back to before with the layout keys (the opposite arrow from a half, ⌃⌥↓ from fill) brings back the frame it had before the drag | — |

Unhappy paths:
- The window refuses to move or resize (fixed size): it is aligned in the zone as by the keys; one that ignores everything stays where it was dropped, with the alert sound.
- A window that is dragged but does not move (a text selection with ⇧): nothing is shown.
- Full-screen windows, and the desktop, cannot be dragged: nothing.
- Accessibility missing, or window switching off: no zones (the same condition as the layout keys).
- Drop zones switched off in settings: nothing.

## Surface
One borderless panel that ignores the pointer, at the floating level, on every desktop; it never takes focus. Colours `Tokens.Color.dropZoneFill` (accent at 20 %) and `dropZoneEdge` (accent); Increase Contrast: edge 3 points. Both appearances use the accent colour.

## Settings
Window Layout › Keyboard page gets a section: toggle "Show drop zones when ⇧ is held while dragging a window", on by default, with the caption "Let go over a zone to arrange the window: a corner for a quarter, a side for a half, the top to fill the screen."

## Input
⇧ while dragging a window by its title bar. No keys of AraUtils are taken; the drag's events are only watched, never changed.

## Motion
None: the preview appears, moves and goes at once.

## Copy
The toggle and caption above. VoiceOver: the preview panel is not an accessibility element; the arrangement is reported as by the keys (the window's own move).

## Budgets
Pointer moved to preview shown: within one frame (under 16 ms on the main thread per drag event, measured). Let go to window arranged: as the layout keys (under 100 ms for a responsive app).

## Alternatives considered
- **Screen edges without a modifier** — macOS 26 does that itself, and it cannot work at a shared edge, where the pointer crosses to the next screen.
- **Showing all zones at once as targets** — busier, and the window being dragged hides most of them.
- **⌥ or the layout keys' modifiers** — ⌥ is macOS's own tiling, ⌃ makes a right-click.
