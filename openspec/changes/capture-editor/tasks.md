# Tasks

## 1. Core

- [x] 1.1 `EditorDocument`, `Mark`, `MarkKind`, colours and sizes; bounds and hit-testing
- [x] 1.2 `Editor`: tools, drafts, Shift, minimum size, selection, move, delete, recolour, crop, text; undo and redo; tests for every row of `ux.md`'s input table
- [x] 1.3 `CoverColor.mostCommon`; tests
- [x] 1.4 Coordinator: `CaptureEditing`, `edit()` from the corner, `deliverEdited(_:display:)`; tests

## 2. Editor window

- [x] 2.1 `EditorRenderer`: picture, marks, crop; the result at full resolution; tests that a cover leaves no original pixel
- [x] 2.2 Canvas: fitting, pointer input, drafts, selection outline, crop dimming and size, text field
- [x] 2.3 Window and toolbar: tools, colours, sizes, Undo, Redo, Pin, Save, Copy, Done; subtitle; closing sheet
- [x] 2.4 Keys and the Edit menu
- [x] 2.5 The corner's picture opens it on a click; Edit in a pin's menu
- [x] 2.6 App wiring: clipboard, folder, pins, Done through the coordinator, `AppWindows`
- [x] 2.7 VoiceOver labels; snapshots of the editor with each tool's marks, a crop, a selection, light and dark

## 3. Checks and docs

- [x] 3.1 `docs/screen-capture.md`, README bullet, both roadmaps
- [x] 3.2 Unit tests and `openspec validate capture-editor --strict`
- [x] 3.3 Live check: click opens within 150 ms; drawing keeps up; Done puts the marks on the clipboard within 300 ms; a cover leaves no original pixel; closing with changes asks
- [x] 3.4 **With a person at the Mac:** each tool, undo, Done into a message, Save, Pin, the Edit menu
- [x] 3.5 Gate 3 screen review in `ux-review.md`

## 4. QA

- [x] 4.1 `qa-review` skill, recorded in `qa.md`; journeys added
