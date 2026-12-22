## Context
The layout keys go through `LayoutPlanner` and `LayoutMemory` to `WindowMover`. Nothing watches the pointer yet; `ModifierWatcher` has a listen-only tap for modifier changes and left clicks, in the shared `AraPlatform`.

## Decisions
1. **A tap of its own** in `LayoutPlatform` (`WindowDragTap`): listen-only, at the annotated session tap so that a press says which window it went to, for left down, dragged, up and modifier changes. It runs on its own thread and hands events to the main thread; it never blocks or alters them. It starts and stops with the layout keys and the setting.
2. **Pure state in `LayoutCore`**: `DropZones.placement(at:on:)` and `WindowDrag` (pressed window and its frame; moving once its origin moved by 2 points or more with the same size; the target while ⇧ is held; the drop on letting go).
3. **Reading the window's frame** from the WindowServer (`LayoutScreens.frames`, about half a millisecond) at most every 40 ms until the window is moving, then no more: the zone depends on the pointer only.
4. **The drop goes through the memory**: the situation is taken at the frame from before the drag, so ⌃⌥↓ goes back there, and the arrangement is applied with the same code as a key press, 60 ms after the button is let go so that the app has finished its own drag.
5. **The preview** is one reused panel in `AraUtils`, shown and moved without animation.

## Risks / Trade-offs
- An app that keeps moving its window after the drop (some Electron apps) may fight the frame; the keys have the same risk.
- The tap sees all left drags while on; the work per event is a comparison until a window moves.
