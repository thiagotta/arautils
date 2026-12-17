# Design

## Context

`capture-area` shows a `NoticeView` in a borderless, non-activating panel that ignores the mouse and closes after `Motion.confirmation`. The coordinator delivers each capture (`hand(over:)`) and forgets it. Copying and saving report only success.

## Goals / Non-Goals

Goals: act on the last capture from its picture: copy, save, show in Finder, delete, close, drag out. Keep the front app active and the keyboard where it is.

Non-goals: more than one picture at once, editing, keyboard access to the corner (see `ux.md`).

## Decisions

1. **The coordinator keeps the last capture while its picture shows.** A `ShownCapture` (PNG, date, display, folder, clipboard change count or nil, file path or nil) lives from `report` until the picture goes, and only then. Actions go through `CaptureCoordinator.act(_:)` and `dropped()`; the presenter calls `gone()` when the picture leaves for any reason, which drops the PNG. Nothing is kept beyond that, as the roadmap's third rule asks.
2. **Which buttons apply is a pure function.** `ThumbnailAction.available(copied:saved:)` in `CaptureCore`, tested; the view draws what it is given.
3. **Boundaries report what they did, so it can be undone.** `ClipboardWriting.write(png:)` returns the change count after writing (nil when it failed), and `clear(ifUnchangedSince:)` empties it only when nothing was copied since. `CaptureStoring.save` returns the path (nil when it failed), and gains `trash(_:)` and `reveal(_:)`. Callers that only wanted a yes or no compare with nil.
4. **After Copy or Save from the corner, the line is the result for "copy and save".** `CaptureNotice.result(.copyAndSave, copied:saved:)` already has every text; a failure is a problem without a picture, as today.
5. **The panel takes the pointer only while it shows a picture, and never the keyboard.** `canBecomeKey` is false; buttons accept the first mouse, so a click works without activating AraUtils. A tracking area stops and restarts the timer (`Motion.thumbnail`, then `Motion.afterHover`).
6. **Dragging uses a file promise.** An `NSFilePromiseProvider` subclass also writes `public.png` data for targets that take only pictures; when the capture has a file, the file URL is offered instead of the promise. The file is written only at the drop, under the name `CaptureFileName` gives for its date. A drag that ends with an operation removes the picture; a cancelled one leaves it.
7. **Show in Finder falls back to the folder** when the file is no longer there, rather than doing nothing.
8. **Deleting moves to the Trash** with `FileManager.trashItem`, never removes outright.

9. **AraUtils' own shortcuts during its own drag.** While AraUtils is the source of a drag, AppKit's drag loop takes its Carbon hot key events and they are lost, so ⌥⇥ could not bring up the switcher over a drag from the corner (seen by the user). `HotkeyCenter.beginOwnDrag()` turns on an active HID event tap on a thread of its own that takes only the registered shortcuts and delivers them on the main queue, until `endOwnDrag()`. It needs Accessibility, which the switcher already has; without it nothing changes. Drags from other apps never had the problem and do not use it.
10. **The picture does not time out while it is dragged.** The pointer leaves it as soon as a drag begins; the timer stops, and a cancelled drag starts the 2 s of `Motion.afterHover`.

## Risks / Trade-offs

- [A non-activating panel that takes clicks may still activate AraUtils in some cases] → the live check watches activation notifications while clicking a button, as `capture-area` did for the overlay.
- [Some apps take a file promise badly] → the PNG data is on the same pasteboard item; checked by hand in Mail, Messages and Finder.
- [The clipboard change count is per pasteboard and could be compared with another] → kept with the capture, compared only for `NSPasteboard.general`.
- [The PNG stays in memory a few seconds longer] → one capture at a time, dropped when the picture goes.
