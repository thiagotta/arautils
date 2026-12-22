## Why
The layout keys arrange the window in front, but often the hand is already on the pointer, dragging a window. macOS's own tiling cannot use an edge two screens share.

## What Changes
- Holding ⇧ while dragging a window shows a preview of a half, a quarter or the whole of the screen under the pointer, chosen by where the pointer is; letting go there arranges the window, like the layout keys, and remembers its frame from before the drag, for the layout keys' way back.
- A setting on the Window Layout page turns the drop zones off; on by default.

## Capabilities
### Modified Capabilities
- `window-layout`: arranging by dragging with ⇧.

## Impact
`LayoutCore` (zones and the drag's state, pure), `LayoutPlatform` (a listen-only event tap for the left button), `AraUtils/LayoutFeature` (preview panel, applying the drop), `LayoutSettings` and its settings page, two colour tokens, live check, docs.
