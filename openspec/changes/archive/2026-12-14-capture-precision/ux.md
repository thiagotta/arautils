# UX: Hit the exact pixel

## Job
Someone who needs an exact part of the screen, a button, an icon or a column of a table, gets precisely those pixels without a second try and without an editor.

## Moments that matter
1. **Aim.** While choosing, the pixels under the pointer are large enough to see which one the corner lands on.
2. **Correct.** A selection that is one pixel off is fixed by a key, not by starting again.
3. **Again.** The same area as last time, after a change on screen, takes one shortcut.

Everything from `capture-area` stays as it was for someone who ignores all of this: press, drag, release, paste.

## Flow
Additions to the flow of `capture-area`; its other states are unchanged.

| State | What the user sees | Leaves by |
|---|---|---|
| Choosing area | As before, plus the magnifier beside the pointer | Arrow keys → moves the pointer, stays · Return → Dragging, begun where the pointer is · as before |
| Dragging | As before, plus the magnifier | Space held → the selection moves with the pointer, released → resizing again · ⇧ held → square · ⌥ held → grows from where it began, in both directions · arrow keys → moves the pointer · release, or Return when begun by Return → Delivering, or Adjusting when "Adjust before capturing" is on · Escape, right-click → Choosing area |
| Adjusting | The selection with eight handles, no magnifier, size as before | Arrow keys → moves it · ⌥ arrow keys → moves its right or lower edge · drag a handle → resizes, with the magnifier · drag inside → moves · drag outside → Dragging, a new selection · Return, Enter, double-click inside → Delivering · Escape, right-click → Choosing area |
| Choosing window | As before | Return → captures the window under the pointer · as before |
| Idle | Nothing | Shortcut for the previous area, or "Capture Previous Area" → Delivering that area, without an overlay |

Unhappy paths
- **No previous area yet:** the menu item is dimmed; its shortcut does nothing but beep.
- **The previous area's display is gone:** the same place on the display the pointer is on, when it fits there. Otherwise a problem in the corner, and nothing is captured.
- **The display's resolution changed since:** the area is clamped to the display, as a drag would be.
- **Arrow keys at the edge of a display:** the pointer or the selection stops at the edge.
- **⌥ arrow keys shrinking below 4 points:** the side stays at 4 points.
- **⇧ square past the edge:** the square stops at the shorter of the two distances to the edge.
- **Space held before the button goes down:** Space switches to choosing a window, as in `capture-area` and macOS.

## Surface
**Magnifier**, while choosing an area, dragging and dragging a handle:
- A rounded square of 120 × 120 pt, `radius.tile`, showing 15 × 15 pixels of the frozen picture around the pointer, one pixel = 8 pt, drawn without smoothing.
- A grid of hairlines between the pixels in `captureEdgeOutline` at 15%, and the pixel under the pointer framed by the capture edge (white, with a black hairline outside). The edge of the magnifier is the capture edge as well.
- Placed `space.xl` below and right of the pointer; on the other side horizontally or vertically when it would leave the display. Never under the pointer, the selection's size label wins over it when both want the same place: the magnifier then goes to the opposite corner.
- Not in the picture: it is on the overlay, like the selection.
- Off in window mode, and while adjusting without a button down.

**Handles**, while adjusting: 8 × 8 pt squares, white with a black hairline outside, at the corners and the middle of each side; the middle ones only on sides of at least 40 pt. Pointer: the system's frame resize cursor of that handle, open hand inside the selection, closed hand while moving it, crosshair outside.

**Settings**: three shortcuts and two more switches no longer fit on one page, so Screenshots gets two, as the Window Switcher has: "Shortcuts" (symbol `keyboard`) and "Capture" (`camera.viewfinder`). The permission notice is on both.

| Page | Group | Row | Control |
|---|---|---|---|
| Shortcuts | | Capture area, Capture full screen | As before |
| | | Capture previous area | Shortcut field, none at first; "Add Shortcut". "The same area as last time, at once." |
| Capture | Selecting | Magnifier | Switch, on. "The pixels under the pointer, enlarged." |
| | | Adjust before capturing | Switch, off. "After you let go, move the edges and press Return to capture." |
| | After capturing | As before | |

**Menu:** "Capture Previous Area" below "Capture Full Screen", with its shortcut, dimmed when there is no previous area.

Appearances: the magnifier and handles are the same in light and dark, as they lie on the user's own screen. Increase Contrast: edges 2 pt, as the selection. Reduce Transparency: nothing to change.

Tokens added: `Capture.magnifierSize` 120, `Capture.magnifierPixels` 15, `Capture.handleSize` 8, `Color.captureGrid` (black 15%). The pattern "Capture overlay" gets the magnifier and the handles.

## Input
| Input | Where | Result |
|---|---|---|
| ← → ↑ ↓ | Choosing area, dragging | The pointer one pixel; with ⇧ ten pixels |
| Return | Choosing area | Begins a selection at the pointer, as a press of the button |
| Return | Dragging begun by Return | Ends it, as a release |
| Space held | Dragging | Moves the selection instead of resizing it |
| ⇧ held | Dragging, dragging a handle | Square |
| ⌥ held | Dragging | From the centre: the start is the middle |
| ← → ↑ ↓ | Adjusting | Moves the selection one pixel; with ⇧ ten |
| ⌥ ← → ↑ ↓ | Adjusting | Moves the right edge (← →) or the lower edge (↑ ↓) one pixel; with ⇧ ten |
| Return, Enter, double-click inside | Adjusting | Captures |
| Space | Adjusting | Nothing |
| Return | Choosing window | Captures the window under the pointer |
| Escape, right-click | Adjusting | Back to choosing an area; the selection is gone |
| Shortcut for the previous area | Anywhere, not while choosing | Captures the last area captured, at once |

A pixel is a pixel of the display, so 0.5 pt on a Retina display. Other keys are swallowed, as before. ⇧ and ⌥ differ from macOS, where ⇧ fixes one side; square and centre are what precision tools offer, and macOS' fixed side is the arrow keys here.

## Motion
None.

## Copy
| Where | Text |
|---|---|
| Menu | Capture Previous Area |
| Settings | Capture previous area · Selecting · Magnifier · The pixels under the pointer, enlarged. · Adjust before capturing · After you let go, move the edges and press Return to capture. |
| Problem, previous area | The previous area was on a display that is not connected. |
| VoiceOver, overlay | Capture area. Drag to select, or move with the arrow keys and press Return at each corner. Space to choose a window, Escape to cancel. |
| VoiceOver, adjusting | Adjust the selection. Arrow keys move it, Option and arrow keys change its size, Return captures. |

## Budgets
| Interaction | Target | Measured by |
|---|---|---|
| Shortcut → frozen picture | unchanged, ≤ 150 ms | `capture.summon`, live check |
| Pointer move → selection and magnifier drawn | ≤ 8 ms on the main thread | `capture.drag` |
| Arrow key → pointer and magnifier moved | ≤ 8 ms | `capture.key` |
| Previous area shortcut → on the clipboard | ≤ 300 ms | `capture.deliver`, live check |

## Alternatives considered
- **Always adjust before capturing** — every capture would need a second step. Release-captures stays the default; adjusting is a switch, because people genuinely differ here.
- **A keyboard selection that moves its own cross instead of the pointer** — two pointers on screen. Moving the real pointer keeps the magnifier, the cursor and a later mouse move in step.
- **Coordinates or the colour in the magnifier** — colours and measuring are `capture-measure`. The size label already says what matters while dragging.
- **A circle as magnifier** — loses the corners of the grid; the rounded square matches the other surfaces.
- **Magnifier only while ⌥ is held** — hard to find, and ⌥ is taken for the centre. A switch in the settings instead.
- **Remembering the last area only until quitting** — the previous area is geometry, not content, so it may be kept: rule 3 of the roadmap is about pictures.
- **⇧ fixing one side, as macOS** — square is more often wanted; one side is fixed by the arrow keys while adjusting.
