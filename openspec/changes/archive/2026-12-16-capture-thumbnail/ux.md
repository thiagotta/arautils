# UX: acting on a capture from the corner

## Job
Someone who has just taken a screenshot wants to put it somewhere else (a message, a document, a folder), keep it, or throw it away, without opening another app first.

## Moments that matter
1. **Right after the capture.** The picture in the corner is the same as today and appears as fast. Nothing changes for someone who only pastes.
2. **Pointer over it.** The actions are there in the first frame, and the picture does not go while the pointer is on it.
3. **Dragging it out.** It lands as a PNG file or picture wherever it is dropped, and the corner is clear afterwards.

## Flow
| State | What the user sees | Leaves by |
|---|---|---|
| Idle | nothing | a capture is delivered → Showing |
| Showing | the picture and the result line ("Copied", "Saved to Screenshots"), as today | 5 s pass → Idle; pointer enters → Hovered; another capture starts → Idle, at once |
| Hovered | the same panel, the line replaced by a row of buttons | pointer leaves → Showing, with 2 s left; a button → its result; drag begins → Dragging |
| Dragging | the picture follows the pointer as a drag image; the panel stays | dropped somewhere that takes it → Idle; cancelled (Escape, dropped nowhere) → Hovered or Showing |

Results of the buttons:

| Button | Shown when | Does | Then |
|---|---|---|---|
| Copy (`doc.on.doc`) | this capture was not put on the clipboard | copies it | line "Copied and saved to <folder>"; button gone |
| Save (`square.and.arrow.down`) | it has no file | saves it as a capture would be, in the chosen folder | line "Copied and saved to <folder>"; Save becomes Show in Finder |
| Show in Finder (`folder`) | it has a file | opens a Finder window with the file selected | Idle |
| Delete (`trash`) | always | moves its file to the Trash; empties the clipboard if it still holds this capture and nothing newer | Idle |
| Close (`xmark`) | always, at the right end | nothing else | Idle |

Unhappy paths:
- Saving from the corner fails → the problem as today ("Copied, but could not save to <folder>."), without the picture.
- Copying from the corner fails → "Saved to <folder>, but could not copy."
- Delete: the file was moved or renamed meanwhile → "The file could not be moved to the Trash." The clipboard is still emptied when it holds the capture.
- Delete after something else was copied → the clipboard is left alone.
- Drop target that takes neither files nor pictures → the drag is refused by the target and the corner stays.
- Show in Finder when the file was moved meanwhile → the folder opens instead.
- A problem (no picture) behaves as today: no buttons, no clicks, 5 s.
- Capture of a few pixels: the panel is never narrower than the button row.

## Surface
- Container: unchanged (`HUDBackgroundView`, `radius.tile`, `space.sm` padding, `space.lg` from the visible frame's lower right corner, shadow).
- Width: the widest of picture, result line and button row, so hovering never changes the size or position of the panel.
- Button row: the height of the result line (20 pt), in its place. Borderless buttons of 24 × 20 pt, SF Symbols at 13 pt, `secondaryLabelColor`, `labelColor` and a `selectionFill` rounded rect (`radius.thumb`) under the pointer. Gap `space.xs`. Action buttons from the left, Close at the right end.
- Picture: the pointer is the open hand over it; dragging uses the picture itself at its corner size as the drag image.
- Appearances: as the confirmation today; the button symbols follow the label colours, which Increase Contrast strengthens. Under Reduce Transparency the background is opaque, as today.

Tokens added to the design system: `Motion.thumbnail` (5 s) and `Motion.afterHover` (2 s), replacing `Motion.confirmation` (2 s).

## Input
| Input | Result |
|---|---|
| Pointer enters | buttons; the timer stops |
| Pointer leaves | the line again; 2 s more |
| Click a button | its action; the app in front stays active and keeps the keyboard (Show in Finder brings Finder forward) |
| Drag the picture | a file named like a saved capture ("Screenshot 2026-12-14 at 14.41.37.png"), and the picture for apps that take pictures |
| Click the picture | nothing yet (the editor in `capture-editor` will open here) |
| Keys | never reach the corner; it does not take the keyboard |

## Motion
None. The row replaces the line in one frame; the panel appears and goes at once, as today.

## Copy
| Where | Text |
|---|---|
| Button help and VoiceOver | "Copy", "Save", "Show in Finder", "Delete", "Close" |
| Line after Copy or Save from the corner | "Copied and saved to <folder>" |
| Problem after Delete | "The file could not be moved to the Trash." |
| VoiceOver, panel | "Capture, <result line>" |

## Budgets
| Interaction | Target | Measured by |
|---|---|---|
| Capture to picture in the corner | unchanged (`capture.deliver`) | live check |
| Pointer enters → buttons | one frame (16 ms) | live check, posted pointer moves |
| Save from the corner → file exists | 100 ms | live check |
| Drop → file at the target | 300 ms | live check, drop on a window of its own |

## Alternatives considered
- **Buttons always visible** — the corner would be busier for everyone who only pastes; hover is how macOS and the apps people know do it.
- **Keyboard shortcuts while the picture shows** — global keys that work only for five seconds are surprising, and would take keys from the app in front. The result is already on the clipboard or in the folder; the corner is a shortcut, not the only way.
- **A temporary file for dragging** — would keep a copy the user did not ask for. A file promise writes the file only where it is dropped.
- **Open in Preview on click** — needs a file too; the click is kept for the editor.
- **A setting for how long it stays** — hovering keeps it, Close removes it; no setting until people ask.
