# UX: pinning a capture

## Job
Someone who captured something to look at while they work (a design to copy, numbers to type, instructions) keeps it on screen, above the windows they type in, for as long as they need it.

## Moments that matter
1. **Pinning.** One click on the picture in the corner, and the capture stands exactly where it was taken, at its real size. Nothing else moves.
2. **Living with it.** It stays above other windows, on every desktop, and moves or shrinks out of the way with the pointer alone.
3. **Getting rid of it.** One click, or Escape after clicking it.

## Flow
| State | What the user sees | Leaves by |
|---|---|---|
| Corner, hovered | the buttons as today, with Pin (`pin`) after Copy/Save and before Delete | Pin → Pinned; everything else as today |
| Pinned | the capture without a frame, a thin outline and a shadow, where it was captured; the corner is gone | Close → gone; another capture → stays |
| Pinned, pointer on it | a close button in its top-left corner, the open hand | pointer leaves → Pinned |
| Pinned, clicked | the same; it takes the keyboard (Escape, ⌘C, ⌘W, ⌘0) without bringing AraUtils forward | click elsewhere → the keyboard goes back to the app clicked |

Where it stands:
- An area or a window: exactly over the place it was captured, so at first it looks as if the screen stood still there.
- The full screen, or anything larger than 80 % of the screen's visible width or height: scaled down to fit half of it, centred.
- Each further pin of the same place is moved 24 pt down and right, so none hides another completely.

Unhappy paths:
- The display it was captured on is gone: on the main display, centred.
- Many pins: each is its own window; there is no limit. Close All Pins in the menu bar menu takes them away together; the item is there only while there are pins.
- AraUtils quits: pins go. They are never kept.
- A problem in the corner has no picture, so no Pin.
- Capture text: the corner has no buttons, so no Pin.

## Surface
- Panel: borderless, non-activating `NSPanel`, level `.floating`, on all desktops and over full-screen apps, shadow. Not in the switcher (it is not a window people switch to).
- Content: the picture at its size in points, drawn without interpolation at 100 %; outline `thumbnailOutline` one pixel wide, so a white capture does not dissolve into a white page. No corner radius: it is a piece of the screen.
- Close: 20 pt circle at 6 pt from the top-left corner, `badgeFill` with a white `xmark` at 9 pt bold, only while the pointer is on the pin (like a window's close button over a picture in Quick Look).
- Pointer: open hand over the picture, closed while moving it, arrow over Close.
- Context menu (right-click or ⌃-click): Copy, Actual Size, Close; Close All Pins when there are several.
- Appearances: the picture is the user's pixels; only the close badge and outline are ours, and they do not depend on the appearance. Reduce Transparency changes nothing (no glass).

## Input
| Input | Result |
|---|---|
| Drag anywhere on it | moves it; it may cross onto another display |
| Scroll up or down on it, or pinch | larger or smaller around the pointer, between 10 % and 400 % of its size, never larger than the screen |
| Double-click | back to its actual size |
| Click Close, ⌘W, or Escape while it has the keyboard | it goes |
| ⌘C while it has the keyboard | the capture at full size on the clipboard |
| ⌘0 | actual size |
| Other keys | go nowhere; the pin is not a text field |

## Motion
None. Pins appear, resize and go at once.

## Copy
| Where | Text |
|---|---|
| Corner button help and VoiceOver | "Pin" |
| Pin close button | "Close" |
| Context menu | "Copy", "Actual Size", "Close", "Close All Pins" |
| Menu bar menu, while there are pins | "Close All Pins" |
| VoiceOver, pin | "Pinned capture, 640 by 400" |

## Budgets
| Interaction | Target | Measured by |
|---|---|---|
| Click Pin → pin on screen | one frame (16 ms) after the click is handled | live check |
| Scroll → new size | one frame | live check, posted scroll events |

## Alternatives considered
- **A Pin shortcut while choosing** (Shottr pins from the overlay) — an extra key for a rarer need; the corner is one click away. Can come with `capture-shortcuts`.
- **Pins centred on the screen** — the capture would jump; standing where it was taken makes it obvious what it is.
- **A frame with a title bar** — pins are references, not documents; a frame takes room and looks like an app window.
- **Opacity and clicking through** — useful for overlaying a design, but another mode to explain. Later, if asked.
- **Dragging the picture out of a pin** — dragging moves it; the corner already drags out, and ⌘C copies.
