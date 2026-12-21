# UX: drawing past the edge of a capture

**Job:** circle or underline something that sits at the edge of a capture, or write a note beside it, without the mark being cut off.

**Moments:** the stroke leaves the picture and keeps drawing; letting go, the picture has grown to hold it; the result has the room, and nothing else changed.

## Flow
| State | What the user sees | Next |
|---|---|---|
| Drawing inside | as now | — |
| Drawing past the edge | the stroke goes on over the window's background, up to the window's inner margin (`Tokens.Space.lg`), where the pointer stops counting | let go → grown |
| Grown | the picture's frame now takes in the mark; the new room shows a light checkerboard, meaning "clear in the result". The picture stays where it was while the grown frame fits the window; otherwise it is fitted and centred again, as after a crop | ⌘Z → the mark and the room go together |
| Moved past the edge | with Select, dragging a mark past the edge grows the frame the same way | — |

Unhappy paths:
- A cover past the edge covers only the capture: there is nothing outside to hide, so it neither grows the frame nor fills the room.
- Deleting the mark that grew the frame keeps the room; Undo or Crop take it away.
- The window is small: the room you can draw in is what the window shows; make the window bigger for more.
- Crop stays inside the current frame, room included, so it can keep a mark and cut the room on another side.

## Surface
- The frame (picture plus room) has the canvas's shadow; the room is a checkerboard of 8-point squares in `editorClearA` and `editorClearB`, in both appearances, so marks in any of the six colours stay visible over it.
- Marks are drawn above the room exactly as above the picture.
- The result: PNG with the room fully transparent, at the capture's scale.

## Input
Unchanged keys. Every drawing tool except Cover may leave the picture; the pointer counts up to the window's inner margin and is held at it beyond.

## Motion
None. Growing is immediate, on letting go.

## Copy
No new strings. The window's accessible label already gives the frame's size.

## Budgets
Drawing past the edge costs what drawing inside does: under one frame (live check).

## Alternatives considered
- **Pad with white or the edge's colour** — white is wrong in dark apps and the edge's colour guesses; clear lets whatever it is pasted into show through.
- **Grow while drawing** — the picture would move under the pointer mid-stroke.
- **Shrink when the mark is deleted** — surprising if the user then adds another; Undo and Crop already do it on purpose.
