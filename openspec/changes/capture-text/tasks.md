# Tasks

## 1. Core

- [x] 1.1 `CaptureKind.text`, chosen like an area in `CaptureMachine`; tests
- [x] 1.2 `ReadText`, `clipboardText`, notices `copiedText`, `copiedCode`, `noText`, `notRead`; tests for one line, several, codes winning, nothing
- [x] 1.3 `CaptureReading` and `ClipboardWriting.write(text:)`; the coordinator reads for `text`, with patience, without touching the previous area or the folder; tests with fakes
- [x] 1.4 Default shortcut ⌃⇧⌘2 and its stored form; tests

## 2. Platform and app

- [x] 2.1 `VisionReader`: cut, text and codes at once, lines in reading order; tests on rendered text and a generated QR code
- [x] 2.2 `Clipboard.write(text:)`
- [x] 2.3 Overlay instructions for reading
- [x] 2.4 `ShortcutPurpose`, menu item "Capture Text", settings row; snapshots of the Shortcuts page and the new notices

## 3. Checks and docs

- [x] 3.1 `docs/screen-capture.md`, README bullet, roadmap status
- [x] 3.2 Unit tests and `openspec validate capture-text --strict`
- [x] 3.3 Live check: read a window of known text and a QR code of its own; time release → clipboard; nothing found leaves the clipboard
- [x] 3.4 **With a person at the Mac:** text in a picture, a video or a PDF, a QR code on screen, the menu item
- [x] 3.5 Gate 3 screen review in `ux-review.md`

## 4. QA

- [x] 4.1 `qa-review` skill, recorded in `qa.md`; journeys added
