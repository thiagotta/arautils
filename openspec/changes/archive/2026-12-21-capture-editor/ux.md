# UX: editing a capture

## Job
Someone who just captured something wants to point at a part of it, frame it tighter, add a word, or hide what others should not see, and then paste or keep the result, in seconds and without opening another app.

## Moments that matter
1. **Opening.** A click on the picture in the corner, and the capture is in a window, ready for the pen, in under 150 ms.
2. **Marking.** Drag and it is there: arrows, boxes, covers and text follow the pointer in every frame, in the colour chosen.
3. **Out again.** Return with ⌘, or Done: the edited capture is on the clipboard and the window is gone. What was covered is gone from the pixels.

## Flow
| State | What the user sees | Leaves by |
|---|---|---|
| Corner | the picture as today; the pointer on the picture is the open hand | click (no drag) → Editing; drag → out, as today |
| Pin | a pin | Edit in its menu → Editing; the pin stays |
| Editing | a window "Edit Capture": toolbar, the capture fitted to it, the Pen chosen, red | Done or ⌘↩ → copied, window gone, the corner shows the result; Close, ⌘W or Escape → closed, after asking when there are uncopied changes |
| Drawing | the shape follows the pointer | pointer up → the shape is added and selected; Escape → the shape is dropped |
| Typing | a text field at the click, in the chosen colour and size | Return or a click elsewhere → the text is added; Escape → dropped |
| Asking | a sheet "Copy the edited capture before closing?" [Copy] [Don't Copy] [Cancel] | Copy → copied and closed; Don't Copy → closed; Cancel → Editing |

The capture that was copied or saved before editing is left as it was; the edited one is a new capture.

Unhappy paths:
- A tiny capture (a few points): the canvas is shown at 100 % in the middle of a window of the smallest size, 820 × 360, wide enough for the whole toolbar.
- A huge capture: fitted to 85 % of the screen; never above 100 %.
- Crop smaller than 4 points: ignored.
- Text left empty: nothing is added.
- Saving fails: the subtitle says "Could not save to <folder>." and nothing is lost.
- Copying fails: the subtitle says "Could not copy." and the window stays.
- Several editors at once: each its own window; nothing shared but the clipboard.

## Surface
- Window: titled, closable, resizable, "Edit Capture", unified toolbar, content background `windowBackgroundColor`. Opens centred on the screen the capture was taken on. While it is open AraUtils is in the Dock and its windows are in the switcher, as with Settings.
- Toolbar, leading: tools as one segmented control of symbols, the selected one in the accent colour: Select (`cursorarrow`), Crop (`crop`), Pen (`pencil`), Arrow (`arrow.up.right`), Box (`rectangle`), Text (`textformat`), Cover (`rectangle.fill`). Then colour: six swatches in a pop-up (red, yellow, green, blue, black, white); then size: Thin, Medium, Thick (`line` weights) as a segmented control of three.
- Toolbar, trailing: Undo, Redo (`arrow.uturn.backward`, `arrow.uturn.forward`), Pin (`pin`), Save (`square.and.arrow.down`), Copy (`doc.on.doc`), and Done as the prominent button.
- Canvas: the capture centred with `space.lg` around it, fitted to the window and never above 100 %, with a shadow; drawn without interpolation at 100 %.
- Shapes: Pen — the path the pointer took, smoothed, with round ends, in the line width. Arrow — a line with a filled head whose length is 4 × the line width, at least 10 pt. Box — a stroked rectangle. Text — bold system font, 16, 24 or 36 pt by size, in the colour. Cover — a solid rectangle filled with the colour most common along its edge, so that text on a page disappears into the page.
- Selected shape: a dashed outline in the accent colour around its bounds; colour and size changes apply to it.
- Crop being drawn: the outside dimmed with `captureDim` and the size in points beside it, as when capturing.
- Title bar subtitle: what happened last ("Copied", "Saved to Screenshots", or a problem).
- Appearances: the chrome follows the system; the canvas is the user's pixels.

## Input
| Input | Result |
|---|---|
| V, C, P, A, R, T, B | Select, Crop, Pen, Arrow, Box, Text, Cover (also in each button's help) |
| Drag with Pen | a free line where the pointer goes; ⇧ makes it straight, for underlining |
| Drag with Arrow, Box, Cover | a new shape; ⇧ keeps arrows at 45° steps and boxes square |
| Drag with Crop | the area to keep, applied when let go |
| Click with Text | a text field there; Return adds it |
| Click with Select | selects the shape under the pointer (the topmost); drag moves it; double-click a text edits it |
| Delete or ⌫ | removes the selected shape |
| ⌘Z, ⇧⌘Z | undo, redo, one step per shape, move, crop, colour or deletion; also in the Edit menu |
| ⌘C | copies the edited capture; the window stays |
| ⌘S | saves it as a new file in the capture folder; the window stays |
| ⌘↩ or Done | copies and closes |
| Escape | drops what is being drawn or typed; else deselects; else closes (asking first when there are uncopied changes) |
| ⌘W, close button | closes (asking first likewise) |

## Motion
None. Shapes and tools change in the frame they are asked for.

## Copy
| Where | Text |
|---|---|
| Window title | "Edit Capture" |
| Tool help and VoiceOver | "Select (V)", "Crop (C)", "Pen (P)", "Arrow (A)", "Box (R)", "Text (T)", "Cover (B)" |
| Colours | "Red", "Yellow", "Green", "Blue", "Black", "White" |
| Sizes | "Thin", "Medium", "Thick" |
| Buttons | "Undo", "Redo", "Pin", "Save", "Copy", "Done" |
| Subtitle | "Copied", "Saved to <folder>", "Could not copy.", "Could not save to <folder>." |
| Closing sheet | "Copy the edited capture before closing?" / "Your changes are lost otherwise." / "Copy", "Don't Copy", "Cancel" |
| Pin menu | "Edit" |
| VoiceOver, canvas | "Capture being edited, 640 by 400, 3 marks" |

## Budgets
| Interaction | Target | Measured by |
|---|---|---|
| Click on the picture → editor window with the capture | 150 ms | live check (`capture.edit`) |
| Drag event → shape drawn | one frame (16 ms) | live check, median over a drag |
| Done → edited capture on the clipboard (a full Retina screen) | 300 ms | live check |

## Alternatives considered
- **The arrow chosen at first** — the plan had it; in use the user mostly circles or underlines, which the pen does in one stroke. Freehand moved here from `capture-annotations`.
- **The editor after every capture** (Shottr asks) — most captures are pasted as they are; the click is one step for those that need marking. A setting can come when asked.
- **Editing in the corner** — no room, and it does not take the keyboard.
- **Blur or pixelate for hiding** — both can be undone by software; a solid cover in the page's own colour hides for real. Pixelation comes in `capture-annotations` as a look.
- **Replacing the original file on Save** — a new file keeps both and never overwrites, as every capture does.
- **Handles to resize shapes** — move and delete cover most mistakes; redraw for a new size. Later, if missed.
