## Context
Marks are values in `CaptureCore` (`MarkKind`); `EditorRenderer` draws them the same way on screen and into the result. Covers are clipped to the capture and filled from its pixels, through a closure the window gives the editor.

## Decisions
1. **Five mark kinds**: `.highlighter([CGPoint], color, size)`, `.oval(CGRect, color, size)`, `.step(Int, at: CGPoint, color, size)`, `.spotlight(CGRect)`, `.pixelate(CGRect)`. Values only; how they look is the renderer's.
2. **Spotlight and pixelate are clipped like covers** and never grow the frame. Hidden kinds (cover, pixelate) are drawn first, then one dimming for all spotlights (the capture's rectangle less their union), then the other marks in order.
3. **Pixelating** reads the capture's pixels under the rectangle into a bitmap of one pixel per 12-point block (Core Graphics averages them when drawing small with high interpolation), and draws that back enlarged with no interpolation. The renderer keeps the last results by rectangle, so redrawing the canvas costs nothing; the draft recomputes, which is a small bitmap.
4. **Steps number themselves** from the document: one more than the highest step there. Restyling keeps the number; Undo brings back what was.
5. **Hit order**: marks other than spotlight and pixelate are tried first, topmost first, so that what is drawn on top of a large area is selectable.
6. **Tool groups** live in the UI: `EditorTool` stays a flat list; the toolbar maps nine segments to groups and remembers the last tool in each. A segment's menu (`NSSegmentedControl.setMenu(_:forSegment:)`) lists the group.

## Risks / Trade-offs
- Pixelated text with large letters may still be read or reconstructed; the help says so and Cover stays the default way to hide.
- Multiply for the highlighter darkens dark pictures little; on dark backgrounds the highlight is faint. Acceptable: it is a highlighter.
