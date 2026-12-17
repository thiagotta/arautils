# Tasks

## 1. Core

- [x] 1.1 `ThumbnailAction` and `available(copied:saved:)`; tests for each destination and each failure
- [x] 1.2 `ClipboardWriting` returns change counts and clears if unchanged; `CaptureStoring` returns paths, trashes and reveals; update fakes and callers
- [x] 1.3 `CaptureCoordinator`: keeps the shown capture, `act(_:)`, `dropped()`, `gone()`, problems after actions, the new notice; tests with fakes for every row of `ux.md`
- [x] 1.4 `CaptureNotice.notDeleted` and its text

## 2. Platform and corner

- [x] 2.1 `Clipboard` change counts and clearing; `CaptureStore` path, Trash and Finder
- [x] 2.2 The corner: pointer tracking, button row in place of the line, width never below the row, timer paused on hover; the panel never becomes key
- [x] 2.3 Dragging: file promise with PNG data, the saved file when there is one, dropped and cancelled
- [x] 2.4 Tokens `Motion.thumbnail` and `Motion.afterHover` in `AraDesign` and `docs/design/design-system.md`
- [x] 2.5 Snapshots: each set of buttons, a tiny capture, light and dark, increased contrast
- [x] 2.6 VoiceOver labels for the panel and buttons

## 3. Checks and docs

- [x] 3.1 `docs/screen-capture.md`, README bullet, roadmap status
- [x] 3.2 Unit tests and `openspec validate capture-thumbnail --strict`
- [x] 3.3 Live check: hover stops the timer and shows buttons in a frame; Save writes the file; Delete trashes it and clears the clipboard; a click leaves the app in front active; a drop on a window of its own gets the file; a cancelled drag writes nothing
- [x] 3.4 **With a person at the Mac:** drag into Finder, Mail or Messages; each button
- [x] 3.5 Gate 3 screen review in `ux-review.md`

## 4. QA

- [x] 4.1 `qa-review` skill, recorded in `qa.md`; journeys added
