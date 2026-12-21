# Tasks

## 1. Core

- [x] 1.1 `EncodedCapture.picture`; `Shown` keeps the picture and the frame it was captured at
- [x] 1.2 `ThumbnailAction.pin`, its place among the buttons, title and symbol
- [x] 1.3 `CapturePinning`, `PinRequest`; `act(.pin)` removes the picture and pins; tests with a fake
- [x] 1.4 `PinPlacement`: where it stands, cascading, scaled to fit, resizing around a point; tests

## 2. Pins

- [x] 2.1 `PinController` and the pin panel: drawing, outline, shadow, moving, close button on hover, pointer shapes
- [x] 2.2 Scrolling and pinching to resize, double-click and ⌘0 for actual size; Escape, ⌘W, ⌘C; context menu
- [x] 2.3 App wiring: the controller, copying through `Clipboard`, Close All Pins in the menu bar menu
- [x] 2.4 VoiceOver labels; snapshots of a pin, hovered, and the corner with Pin

## 3. Checks and docs

- [x] 3.1 `docs/screen-capture.md`, README bullet, both roadmaps
- [x] 3.2 Unit tests and `openspec validate capture-pin --strict`
- [x] 3.3 Live check: Pin from the corner puts a pin where the capture was, the app in front stays active; scrolling resizes; ⌘C copies; Escape closes; Close All Pins
- [x] 3.4 **With a person at the Mac:** pin an area, move it, resize it, switch desktops, close it
- [x] 3.5 Gate 3 screen review in `ux-review.md`

## 4. QA

- [x] 4.1 `qa-review` skill, recorded in `qa.md`; journeys added
