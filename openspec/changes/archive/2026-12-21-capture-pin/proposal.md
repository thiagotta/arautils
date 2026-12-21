# Proposal

## Why

A capture is often taken to be looked at, not sent: a design to copy, numbers to type in, a step-by-step to follow. Today the picture goes from the corner after a few seconds, and keeping it in view means opening it in Preview and juggling windows. This is step S6 of `docs/screen-capture-roadmap.md`.

## What Changes

- The corner gets a Pin button. Pinning puts the capture in a borderless window above other windows, on every desktop, exactly where it was captured.
- A pin moves when dragged, resizes with scrolling or a pinch, returns to its size with a double-click, copies with ⌘C, and goes with its close button, Escape or ⌘W.
- Pins are never kept: they go when closed or when AraUtils quits. "Close All Pins" in the menu bar menu takes them all away.

Out of scope, with the change that covers it:
- Editing a pinned capture: `capture-editor`.
- Pinning straight from the overlay with a key: `capture-shortcuts`.
- Opacity and clicking through a pin: not planned until asked.

## Capabilities

### New Capabilities
- `capture-pin`: keeping a capture above other windows.

### Modified Capabilities
- `capture-output`: the corner offers Pin.
- `app-shell`: the menu bar menu offers Close All Pins while there are pins.

## Impact

- `CaptureCore`: `ThumbnailAction.pin`; the coordinator keeps the full picture and where it was captured while it is in the corner, and hands both to a new `CapturePinning` boundary. Where a pin stands is pure and tested.
- `CaptureUI`: the pin panel and a controller for all pins.
- Executable: wiring, the menu item, snapshots, a live check, docs. No settings, no permission, no dependency.
