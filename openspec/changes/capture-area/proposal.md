# Proposal

## Why

Taking a picture of part of the screen and pasting it is something people do many times a day. macOS can do it, but with a four-key chord for the clipboard and no path to the precise selection, annotation and text recognition that make Shottr worth installing. This change brings the basic capture to AraUtils and lays the foundation for those steps (see `docs/screen-capture-roadmap.md`).

## What Changes

- A shortcut (⌘⇧2) freezes the screen; dragging selects an area and releasing captures it.
- Space switches to choosing a window, which is captured by itself even when something covers it.
- A second shortcut (⌘⇧1) captures the display the pointer is on.
- A capture is copied, saved as a PNG file, or both, as set. A small picture in the corner confirms it.
- The menu offers both captures; the settings get a page under "Screenshots".
- Screen Recording is explained as needed for screenshots. Capturing works without Accessibility.

Out of scope, with the change that covers it:
- Acting on the picture in the corner: `capture-thumbnail`.
- Magnifier, adjusting the selection, selecting by keyboard, repeating the last area: `capture-precision`.
- Text recognition: `capture-text`. Editing: `capture-editor`. Pinning: `capture-pin`.
- Taking ⌘⇧3 and ⌘⇧4 over from macOS, and capturing after a delay: `capture-shortcuts`.
- Scrolling capture: `capture-scrolling`.
- One area across two displays, HDR pictures, and the pointer in the picture: not planned.

## Capabilities

### New Capabilities
- `screen-capture`: starting a capture, choosing an area or a window, capturing the full screen, and cancelling.
- `capture-output`: what a capture contains, where it goes, and how the user learns about it.

### Modified Capabilities
- `settings`: adds the page for capturing; the rule against ⇧ now applies to the window switcher's shortcuts only.
- `permissions`: adds what Screen Recording means for screenshots.
- `app-shell`: adds the two captures to the menu.

## Impact

- New modules `CaptureCore`, `CapturePlatform` and `CaptureUI` with their tests. The switcher's modules do not change, except that opening the switcher ends a capture, which the composition root arranges.
- `ShortcutRecorder` becomes usable for shortcuts of either utility.
- Shared files touched: `Package.swift`, `Tokens.swift`, the settings, menu and setup windows, the design system, README.
- No new permission and no dependency.
