# Design

## Context

`CaptureMachine` lets the user choose an area or window and emits `.deliver(target)`; the coordinator cuts the frozen picture, encodes it and hands it to the clipboard or the folder. Vision's Swift API (`RecognizeTextRequest`, `DetectBarcodesRequest`, macOS 15) reads a `CGImage` on the device.

## Goals / Non-Goals

Goals: text and codes from a chosen area to the clipboard, with the same choosing as an area and a clear result in the corner.

Non-goals: paragraphs, tables, editing before copying, reading the corner's picture after the fact.

## Decisions

1. **A `text` kind that chooses like an area.** The machine treats `.text` as `.area` (cover, freeze all displays, every key). The coordinator remembers the kind of the session and, on `.deliver`, reads instead of delivering a picture. The machine stays unaware of reading.
2. **What to copy is pure.** `ReadText { lines, codes }` in `CaptureCore`; `clipboardText` gives the codes joined by newlines when there are any, otherwise the lines; `notice` gives the line for the corner or the problem. Tested without Vision.
3. **A reader behind a boundary.** `CaptureReading.read(_:pixels:) async -> ReadText?` (nil when Vision failed). The platform's `VisionReader` cuts the pixels, runs both requests at once (`.accurate`, automatic language, language correction), and keeps codes whose payload is a string. Lines are sorted top to bottom, then left to right where their middles are within half a line of each other; Vision's own order is not documented.
4. **Patience.** As for windows, `firstAnswer(within: patience)` gives up after 3 s and reports "could not be read"; Vision's work is dropped, not stopped.
5. **The clipboard takes text.** `ClipboardWriting.write(text:) -> Int?`. The picture is not copied, whatever the destination setting, and nothing is saved.
6. **The corner shows the picture without buttons.** `CaptureEncoding.preview` makes the small picture without encoding a PNG, which first cost the budget (1.16 s instead of 0.39 s in the live check); no `Thumbnail`, so no hover, buttons or drag.
7. **Previous area and destination.** Reading text does not change the previous area; the destination setting does not apply.
8. **Shortcut ⌃⇧⌘2.** Added to `CaptureSettings.defaultShortcuts`, `ShortcutPurpose` ("capturing text") and the menu.

## Risks / Trade-offs

- [Vision's accurate level may take over a second on a large area] → measured in the live check with a `capture.read` signpost; `.fast` is the fallback if the budget is missed.
- [Reading order in columns] → lines are ordered by position, so two columns interleave row by row. Accepted for now; documented.
- [A QR code next to text the user wanted] → codes win, as the roadmap says; choosing an area without the code reads the text.
