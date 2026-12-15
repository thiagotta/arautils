# Design

## Context

Builds on `capture-area` (archived 2026-12-14): a pure `CaptureMachine` turns inputs into effects, `CaptureCoordinator` runs them, one `OverlayPanel` per display shows the frozen picture in a layer with shape layers above it, and `CaptureSettings` is stored by `SettingsStore`. What the user sees and presses is fixed in `ux.md`. The overlay already takes the keyboard once the picture is there and swallows every key but Space and Escape.

## Goals / Non-Goals

**Goals:**
- Every rule about where a corner, edge or pointer goes is pure and tested, in pixels.
- Nothing on the hot path gets slower: the magnifier reuses the frozen picture and draws nothing itself.
- Someone who uses none of it notices no difference.

**Non-Goals:**
- Colours, distances, coordinates (`capture-measure`).
- Adjusting a window capture or the full screen.

## Decisions

**1. The machine learns keys, modifiers and adjusting.** New inputs: `arrow(dx, dy, large, option)`, `confirm` (Return, Enter), `spaceUp` (the existing `space` stays the key going down), `modifiers(square, centred)` and `doubleClick`. A press gains `square`, `centred`, `moving` and `byKeys`; Space while dragging records where the pointer was, so that moving shifts start and end together. A new state `adjusting(Adjustment)` holds the rectangle, its display and an optional grip (`move` or a `handle`, with the rectangle as it was when the grip began). New effects: `movePointer(CGPoint)` and `magnifier(MagnifierFocus?)`. `Mode` gains `adjust`, so that the overlay knows which pointers to show. *Alternative:* a second machine for adjusting. The two share the display, the pointer and cancelling; one machine keeps every transition in one table of tests.

**2. Options travel with the trigger.** `trigger` carries `CaptureOptions` (`showsMagnifier`, `adjusts`, `previousArea`), read from the settings when the shortcut comes. A setting changed during a capture applies to the next one.

**3. Geometry in pixels.** `SelectionGeometry` gains `square`, `centred`, `moved(by:)`, `nudged(_:pixels:)` and `resized(edge:pixels:)`, all clamped to the display and to the minimum of 4 points. A pointer moved by a key first snaps to the pixel grid of its display, then moves by whole pixels, so that a selection drawn by keys has no fraction to round. `SelectionHandles` lists the eight handles of a rectangle (the middle ones only on sides of 40 points or more) and finds the one under a point within 6 points; a handle's drag moves its edges and flips across the opposite edge as a drag would.

**4. The pointer is moved, not imitated.** Keyboard selection moves the real pointer with `CGWarpMouseCursorPosition`, followed by `CGAssociateMouseAndMouseCursorPosition(true)` so that the mouse is not ignored for a quarter of a second afterwards. A warp sends no event, so the machine treats `movePointer` as its own `pointerMoved`. `ScreenReading` gains `movePointer(to:)`. *Alternative:* a cross of our own, which leaves the system pointer elsewhere and two pointers on screen.

**5. The magnifier is a layer of the same picture.** A `CALayer` with the display's frozen `CGImage` as contents, `magnificationFilter = .nearest`, and a `contentsRect` of the 15 × 15 pixels around the pointer, aligned to whole pixels. The grid is a shape layer built once, the centre frame and the edge are shape layers too. A move changes the frame and `contentsRect` in a transaction without actions: no pixels are copied. Where it goes is a pure `MagnifierPlacement` in `CaptureUI`, tested like `SizeLabel`. At the edge of the picture, the parts outside are clear.

**6. Keys in the overlay.** `OverlayView` passes arrows (123–126), Return (36), Enter (76), Space down and up (repeats ignored), Escape, and `flagsChanged` for ⇧ and ⌥. A second click (`clickCount == 2`) becomes `doubleClick`. The pointer shape comes from the mode and, while adjusting, from `SelectionHandles`: `NSCursor.frameResize(position:directions:)` (macOS 15) for handles, open and closed hand for moving, crosshair outside.

**7. The previous area.** After an area is delivered, the coordinator hands it to `onAreaCaptured`, and the feature stores it in `CaptureSettings.previousArea` (display id and rectangle in points) under `capture.previousArea`. `CaptureKind.previousArea` resolves it in the core (`PreviousArea.place(on:pointer:)`): its own display if connected, otherwise the same offset on the display under the pointer if it fits, otherwise nothing. The machine then freezes that one display and delivers the area as it does the full screen. Geometry is not content, so keeping it does not break rule 3 of the roadmap.

**8. Settings and shortcuts.** `CaptureSettings` gains `showsMagnifier` (true), `adjustsBeforeCapturing` (false) and the previous area; `ShortcutPurpose` gains `capturePreviousArea`, with no default shortcut. The recorder, rules and menu treat it like the other two.

## Risks / Trade-offs

- [The warp may be slow, or the mouse may stall after it] → measured in the live check (`capture.key`), and the association call is made after each warp.
- [macOS puts the pointer only on whole points: a warp to 400.5 lands on 400 (seen in the live check)] → on a Retina display the visible pointer moves every second press. The selection, its size and the magnifier's framed pixel keep the exact pixel, as the machine holds it; those are what the user aims with. A pointer drawn by the overlay instead would follow every pixel, but would be a second pointer; not done.
- [The magnifier near the size label covers it] → the placement avoids the label's rectangle; tests for each corner.
- [⇧ and ⌥ mean something else in macOS' own screenshots] → documented in `docs/screen-capture.md`; the arrow keys give macOS' fixed side while adjusting.
- [Return could be pressed with a modifier by habit] → Return with any modifier is treated as Return.
- [A stored display id can belong to another display after reconnecting] → the area is clamped to whatever display has that id; it can only be wrong in place, never outside the screen.
