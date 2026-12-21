# Proposal

## Why

Text in pictures, videos, dialogs and slides cannot be selected, and a QR code on screen cannot be opened without a phone. Retyping is slow and error-prone. The area selection already exists; Vision can read what is in it, on the Mac. This is step S4 of `docs/screen-capture-roadmap.md`.

## What Changes

- "Capture Text", with the shortcut ⌃⇧⌘2 and an item in the menu: choose an area or a window as for a capture, and its text is copied as plain text, lines in reading order.
- When the area holds a QR or other code with text in it, what the code says is copied instead.
- The corner shows the picture and how many lines were copied, or what the code says; "No text found in this area." when there is none, leaving the clipboard alone.
- Recognition runs on the Mac with Vision; nothing leaves it, and nothing is saved.

Out of scope, with the change that covers it:
- Tables and paragraphs, and choosing which text to keep: `capture-editor`.
- Reading text in the picture in the corner after an ordinary capture: not planned (see `ux.md`).

## Capabilities

### New Capabilities
- `capture-text`: reading the text or code in a chosen area onto the clipboard.

### Modified Capabilities
- `settings`: a fourth shortcut.
- `app-shell`: Capture Text in the menu.

## Impact

- `CaptureCore`: a `text` kind, what to copy from what was read, new notices; the coordinator reads instead of delivering a picture.
- `CapturePlatform`: a reader with Vision's `RecognizeTextRequest` and `DetectBarcodesRequest`; the clipboard takes text.
- `CaptureUI`: the instructions for reading.
- Executable: the shortcut, menu item, settings row, snapshots, live check. No new permission and no dependency; Vision is part of macOS.
