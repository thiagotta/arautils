## Why
The editor has the marks most captures need. Tutorials and bug reports ask for more: numbered steps, a highlight over text, an oval round something round, dimming all but one area, and blurring what need not be read.

## What Changes
- Five tools: Highlighter, Oval, Step, Spotlight and Pixelate, with the keys H, O, N, S and X.
- Highlighter shares its button with Pen, Oval with Box, Pixelate with Cover; each button shows the last tool chosen in it and has a menu of both. Step and Spotlight are buttons of their own.
- Spotlight and Pixelate stay on the capture, like Cover.
- The editor's minimum width grows to 900 points.

## Capabilities
### Modified Capabilities
- `capture-editor`: five tools; tools that share a button.

## Impact
`CaptureCore/Editor.swift` (new mark kinds and tools), `CaptureUI/EditorRenderer.swift` (drawing them, pixelating), `CaptureUI/EditorWindow.swift` (toolbar groups), snapshots, live check, docs/screen-capture.md, README bullet.
