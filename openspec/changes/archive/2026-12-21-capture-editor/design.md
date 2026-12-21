# Design

## Context

The coordinator keeps the capture shown in the corner (`Shown`: PNG, full picture, frame, display, date, folder) and hands it to a `CapturePinning` boundary for Pin (S6). The corner's `PreviewView` is a drag source; a click was reserved for this step. AppKit draws; `CaptureCore` stays free of it.

## Goals / Non-Goals

Goals: six tools with the pen first, select/move/delete, undo, a result whose covered pixels are gone, out by Copy, Save, Pin or Done.

Non-goals: resizing shapes, more tools, opening after every capture, editing several captures in one window.

## Decisions

1. **The editor is a value.** `EditorDocument { size, crop, marks: [Mark] }` with `Mark { id, kind }` and `MarkKind` = pen, arrow, box, text, cover, all in points from the capture's top left. `Editor` (a struct) holds the document, tool, colour, size, selection and the draft, and turns pointer input into document changes. Undo is a stack of past documents; every finished gesture pushes one. Tested without AppKit.
2. **What AppKit knows is asked for.** `Editor` takes two closures: `measure(text, fontSize) -> CGSize` for hit-testing text, and `fill(rect) -> EditorRGBA` for a cover's colour. The cover's colour is pure: `CoverColor.mostCommon(_ pixels:)` over the edge pixels, quantised to 4 bits per channel so that anti-aliasing does not split a colour.
3. **One renderer.** `EditorRenderer.draw(document, image:, in:)` draws the picture and the marks in a top-left context. The canvas draws with it at the view's zoom; the result is drawn by it into a bitmap of the crop at the capture's pixel scale, so what is seen is what is copied. A cover is an opaque fill drawn over the picture, so its pixels are replaced in the bitmap.
4. **The window.** `EditorWindowController` in `CaptureUI`: an `NSWindow` with an `NSToolbar`, a canvas view, and an `NSTextField` for typing. Keys are handled by the canvas (`keyDown`, `performKeyEquivalent`) and through the responder chain (`undo:`, `redo:`, `copy:`, `delete:`), so the new Edit menu works. A cover's colour is read from the picture's own bytes.
5. **Ways out are the app's.** The controller calls `onCopy`, `onSave`, `onPin` and `onDone` with the edited `CapturedPicture` and returns the problem or the success text for the subtitle. `CaptureFeature` encodes with `PNGEncoder`, writes with `Clipboard` and `CaptureStore`, pins with the `PinController`, and for Done asks the coordinator to deliver the picture as a capture that was copied (`deliverEdited`), so the corner shows it with its buttons.
6. **Opening.** `CaptureEditing.edit(_:)` takes the same request as pinning. `act(.edit)` is not a button: the picture's click calls `coordinator.edit()`, which removes the picture and opens the editor. The pin's menu calls the feature directly.
7. **AraUtils' windows.** The editor window is shown through `AppWindows.show(_:as:)` ("Edit Capture"), which puts AraUtils in the Dock and its windows in the switcher while it is open.

8. **The pen opens chosen** (the user's review: most marks circle or underline something). A pen mark is the list of points the pointer passed, drawn as a smooth curve through their midpoints with round ends; points closer than half a point to the last are dropped. With Shift it is a straight line from where it began, for underlining. Hit-testing measures the distance to its segments.

## Risks / Trade-offs

- [Letter keys for tools are layout-dependent] → they are also buttons with help; the editor has the keyboard only while it is in front.
- [Text measured in the core by a closure] → the same font is used to draw; tests use a fake measure.
- [Cover's colour on a gradient or photo] → the most common edge colour is still opaque; the pixels are gone, which is the point.
