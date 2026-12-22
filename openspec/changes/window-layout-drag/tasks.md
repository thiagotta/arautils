## 1. Core
- [x] 1.1 `DropZones.placement(at:on:)`; `WindowDrag` state; `LayoutSettings.dropZones`
- [x] 1.2 Unit tests: zones, shared edges, moving detection, ⇧ released, drop

## 2. Platform and app
- [x] 2.1 `WindowDragTap`: listen-only tap for left button and modifiers, events to the main thread
- [x] 2.2 `LayoutFeature`: drag handling, frame reads until moving, preview panel, drop through the memory
- [x] 2.3 Tokens `dropZoneFill`, `dropZoneEdge` (design-system.md); settings switch and caption

## 3. Checks
- [x] 3.1 Snapshot of the preview and of the settings page
- [x] 3.2 Live check: drag the test app's window with ⇧ to a corner and a side; without ⇧; ⌃⌥↓ after
- [x] 3.3 docs/window-switcher.md (layout section), README bullet, journeys
- [x] 3.4 Screen review, then qa-review
