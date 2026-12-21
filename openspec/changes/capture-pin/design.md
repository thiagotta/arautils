# Design

## Context

After S2 the coordinator keeps the capture shown in the corner (`Shown`: PNG, preview, date, display, change count, path) and carries out the corner's buttons. The full-size picture is cut by the encoder and thrown away once encoded.

## Goals / Non-Goals

Goals: one click from the corner to a pin that stands where the capture was taken; moving, resizing, copying and closing without AraUtils taking over.

Non-goals: keeping pins, opacity, clicking through, pinning from the overlay.

## Decisions

1. **The encoder hands back the cut picture.** `EncodedCapture` gains `picture: CapturedPicture` (the full-size cut). `Shown` keeps it, with `frame`: where the capture was on screen in global top-left points (the area, the window's frame) or nil for the full screen. Released with the corner, as today.
2. **Pin is a corner action.** `ThumbnailAction.pin`, after Copy/Save and Show in Finder, before Delete. `act(.pin)` removes the picture and calls `CapturePinning.pin(_:)` with a `PinRequest { picture, png, frame, display }`.
3. **Where a pin stands is pure.** `PinPlacement.frame(for:size:visible:existing:)` in `CaptureCore`: the capture frame when it fits within 80 % of the visible frame, else half the visible frame keeping the aspect, centred; moved by 24 pt while it coincides with an existing pin; kept inside the visible frame. Tested without AppKit. Resizing (`PinPlacement.resized`) is pure too: scale clamped to 0.1…4 and to the visible frame, around a point.
4. **Pins are panels of their own.** `CaptureUI.PinController` owns the pins: each a borderless `NSPanel` with `.nonactivatingPanel`, `canBecomeKey` true (so Escape, ⌘C and ⌘W reach it without activating AraUtils), level `.floating`, `canJoinAllSpaces` and `fullScreenAuxiliary`, moved by its background. The picture is drawn with interpolation off at 100 % and high quality otherwise.
5. **Copy from a pin goes through the app.** The controller calls `onCopy(png)`; the feature writes it with the platform's `Clipboard`. The UI module stays free of the platform module.
6. **Close All Pins.** The controller reports its count; the menu bar menu shows the item while it is above zero.
7. **Not in the switcher.** The switcher lists only windows of other apps and AraUtils' own Settings window; pins are panels at the floating level and are left out like the corner.

## Risks / Trade-offs

- [A pin over the place it was captured can be mistaken for the real thing] → the outline and shadow, and the close button under the pointer, make it a separate thing; the user put it there a moment ago.
- [Scroll to resize collides with scrolling the window underneath] → only while the pointer is on the pin, which is the point of pointing at it.
- [The key pin takes Escape from the app underneath] → only after the user clicked the pin; clicking elsewhere gives the keyboard back.
