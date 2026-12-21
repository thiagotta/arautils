# UX: capturing text

## Job
Someone sees text they cannot select (in a picture, a video, an error dialog, a slide) or a QR code, and wants it on the clipboard to paste elsewhere.

## Moments that matter
1. **Choosing.** Exactly like capturing an area: same frozen screen, magnifier, keys and window choice. Nothing new to learn.
2. **Letting go.** The screen comes back at once; the text is on the clipboard a moment later.
3. **Pasting.** Plain text, lines in reading order, nothing added; for a QR code, what it says, not the words around it.

## Flow
| State | What the user sees | Leaves by |
|---|---|---|
| Idle | nothing | ⌃⇧⌘2, or Capture Text in the menu → Choosing |
| Choosing | the frozen screen, as for an area; the instructions say "Select the text" | an area or a window chosen → Reading; Escape → Idle |
| Reading | the live screen again; nothing else | text found → Copied; nothing found → No text |
| Copied | the picture in the corner with "Copied 3 lines of text" or "Copied: <what the code says>" | 5 s, the pointer on it as for captures, the next capture |
| No text | a problem in the corner: "No text found in this area." The clipboard is unchanged | 5 s |

Unhappy paths:
- Vision fails or takes longer than 3 s → "The text could not be read." Clipboard unchanged.
- Several QR codes → their contents, one per line, in reading order.
- A QR code and text around it → only the code's content.
- A code that holds no text (binary) → read as if there were no code.
- Very small text (under about 6 pixels high) may come out wrong; that is Vision's limit, not reported.
- The "Adjust before capturing" setting applies as for areas; the previous area is not changed by reading text.
- Screen Recording missing → the setup window, as for every capture.

## Surface
- Overlay: unchanged, but its spoken instructions begin "Select the text…".
- Corner: the confirmation as for a capture (picture, one line), without buttons: there is no file to save or show, and the text is already on the clipboard. Dragging the picture is not offered either.
- Settings, Screenshots → Shortcuts: a fourth row, "Capture text", "Select an area to copy the text in it, or what a QR code says."
- Menu: "Capture Text" below Capture Previous Area, with its shortcut.

Tokens added to the design system: none.

## Input
| Input | Result |
|---|---|
| ⌃⇧⌘2 | choose an area to read |
| Everything while choosing | as for an area (Space for a window, arrows, Return, magnifier) |

## Motion
None.

## Copy
| Where | Text |
|---|---|
| Menu | Capture Text |
| Settings row | Capture text / Select an area to copy the text in it, or what a QR code says. |
| Corner, text | "Copied 1 line of text", "Copied 3 lines of text" |
| Corner, code | "Copied: https://example.com/…" (truncated in the middle) |
| Problem | "No text found in this area." |
| Problem | "The text could not be read." |
| VoiceOver, overlay | "Select the text: drag over it, or press Space and click a window. Escape cancels." |

## Budgets
| Interaction | Target | Measured by |
|---|---|---|
| Shortcut → frozen screen | as for an area (150 ms) | live check |
| Release → screen back | one frame | as for an area |
| Release → text on the clipboard | 1 s for 20 lines in a 600 × 400 pt area | live check, `capture.read` signpost |

## Alternatives considered
- **Recognising text in every capture, with a "Copy Text" button in the corner** — runs Vision on every screenshot, for the few people who want text; a separate shortcut says what you want up front.
- **Showing the recognised text to edit before copying** — a window to manage for a two-second task; paste and edit where it goes.
- **Paragraphs and tables (`RecognizeDocumentsRequest`)** — line breaks as on screen are what people expect from text copied out of a picture; tables can come later with the editor.
- **Default shortcut ⇧⌘O or similar** — a letter with ⇧⌘ is taken from every app while AraUtils runs; ⌃⇧⌘2 sits next to ⇧⌘2 and macOS leaves it free.
