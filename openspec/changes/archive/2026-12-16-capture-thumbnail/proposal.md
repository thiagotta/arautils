# Proposal

## Why

After a capture the picture in the corner says where it went, and then goes. To put the capture into a message or a folder, or to throw a bad one away, the user has to go elsewhere: paste, open the folder, find the file. The picture is already there and already the capture; it should be something to act on. This is step S2 of `docs/screen-capture-roadmap.md`.

## What Changes

- The picture in the corner stays 5 seconds instead of 2, and as long as the pointer is on it.
- With the pointer on it, a row of buttons replaces its line: Copy or Save (whichever has not happened), Show in Finder (once there is a file), Delete, Close.
- The picture can be dragged into any app or folder; it arrives as a PNG file named like a saved capture, or as a picture.
- Delete moves the saved file to the Trash and empties the clipboard if it still holds this capture.
- The corner never takes the keyboard, and the app in front stays active.

Out of scope, with the change that covers it:
- Opening the capture to edit it: `capture-editor`.
- Keeping it above other windows: `capture-pin`.
- Finding older captures: `capture-history`.

## Capabilities

### New Capabilities
None.

### Modified Capabilities
- `capture-output`: the confirmation can be acted on; new requirements for its actions and for dragging.

## Impact

- `CaptureCore`: the coordinator keeps the last capture while its picture shows and carries out the actions; which actions apply is pure and tested. `ClipboardWriting` and `CaptureStoring` report what they did (change count, file path) and can undo it.
- `CapturePlatform`: clipboard change counts, saving that returns the path, moving to the Trash, showing in Finder.
- `CaptureUI`: the confirmation takes the pointer, shows the buttons, and is a drag source with a file promise.
- Executable: snapshots, live checks, docs. No settings, no new permission, no dependency.
