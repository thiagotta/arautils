## Why
In use, the marks that matter most (a circle, an underline, a note) often belong at the edge of a capture, and the editor cut them off at the picture's edge.

## What Changes
- Drawing tools other than Cover may draw past the picture, up to the window's inner margin.
- Letting go grows the picture's frame to take in the mark; the new room is clear in the result and shown as a checkerboard in the editor. Moving a mark past the edge grows it too. Undo takes the mark and the room back together.
- Covers stay on the capture.
- Crop works within the current frame, room included.

## Capabilities
### Modified Capabilities
- `capture-editor`: drawing past the edge; cropping within the grown frame.

## Impact
`CaptureCore/Editor.swift` (frame growth, pointer limit), `CaptureUI/EditorWindow.swift` (canvas fills the window, keeps its place), `CaptureUI/EditorRenderer.swift` (the room), two tokens in `AraDesign`.
