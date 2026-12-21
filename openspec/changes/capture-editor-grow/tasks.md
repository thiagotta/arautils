## 1. Core
- [x] 1.1 `Editor.limit`; pointer points held inside it
- [x] 1.2 Adding, editing and moving a mark grow the crop by its bounds, in the same undo step; covers clipped to the capture
- [x] 1.3 Unit tests: growth, limit, undo, covers, crop within the grown frame

## 2. Window
- [x] 2.1 Canvas fills the container; offset and zoom; picture keeps its place while it fits
- [x] 2.2 The room as a checkerboard (`editorClearA`, `editorClearB`, mirrored in design-system.md); shadow around the frame; the draft drawn past the frame
- [x] 2.3 The canvas passes the window's room as the limit on each press
- [x] 2.4 Snapshot `editor-grown`; result test: the room is transparent

## 3. Checks
- [x] 3.1 Live check: a pen stroke past the edge grows the result, and its room is clear
- [x] 3.2 docs/screen-capture.md
- [x] 3.3 Screen review, then qa-review
