## Context
The editor's document has the capture's size, a crop and marks, all in the capture's points. The crop already decides what the result holds.

## Decisions
1. **The crop is the frame, and it may grow past the capture.** Adding or moving a mark sets `crop = crop ∪ bounds(mark)`, held to the pointer's limit, in the same undo step. No new document field: Crop, Pin's position (frame offset by the crop's origin) and the result already follow the crop. The result renders into a clear bitmap, so the room outside the capture is transparent as is.
2. **The limit comes from the window.** `Editor.limit`, in the capture's points, is set by the canvas on each press: the window's content less its inner margin. Pointer points are held inside it. Tests leave it unset (no limit).
3. **The canvas fills the window.** It draws the frame at an offset and zoom; presses outside the picture reach it. The shadow is drawn around the frame instead of following the layer's content, so marks in the room get none.
4. **The picture keeps its place** when the grown frame, at the same zoom and offset, still fits the window's room; otherwise it is fitted and centred, as after a crop.
5. **Covers are clipped to the capture** and do not grow the frame.

## Risks / Trade-offs
- A frame larger than the capture changes the result's size, so pasted results differ from the capture; that is the point.
- Deleting a mark leaves its room; Undo or Crop remove it.
