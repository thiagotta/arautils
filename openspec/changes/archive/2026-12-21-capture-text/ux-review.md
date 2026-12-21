# UX review: capturing text

## Plan review — 2026-12-17
Reviewed: proposal.md, specs (capture-text, settings, app-shell), design.md and tasks.md against ux.md.

| # | Severity | Finding | Why it matters | Resolution |
|---|---|---|---|---|
| 1 | Major | ux.md says lines come "in reading order", but Vision does not document its order. | Pasted text with lines out of order is worse than none. | Fixed: design decision 3 sorts by position; task 2.1 tests it on rendered text. |
| 2 | Minor | Two columns of text interleave row by row. | A newspaper or a two-column slide reads wrong. | Accepted and documented; choosing one column reads it alone. |
| 3 | Minor | "No text found" uses the problem style with a red symbol, though nothing went wrong. | Alarming for an ordinary outcome. | Accepted: it is the only style that says "nothing happened to your clipboard"; the words are calm. Look again in use. |
| 4 | Minor | The corner offers no way to see what was copied beyond the line count. | The user cannot check before pasting. | Accepted: pasting shows it; a code's content is shown in full in the line. |
| 5 | Polish | Reading may take up to a second with nothing on screen. | A pause without feedback. | Accepted: measured (task 3.3); a progress hint only if the budget is missed. |

Checked: every state of the flow has a scenario; the shortcut, menu and settings row are in the specs and tasks; snapshots, live timing and the hand checks are in tasks.

Open after review: none that blocks.

This review was done by the session that wrote the plan, not by a second pair of eyes.

## Screen review — 2026-12-21
Snapshots: `notice-text`, `notice-code`, `notice-no-text`, `notice-not-read` (light and dark), `window-settings-captureShortcuts` with four rows. Seen in use by the user, with a shortcut of their own (⌃⌘F12).

| # | Severity | Screen | Finding | Why it matters | Resolution |
|---|---|---|---|---|---|
| 1 | Major | Corner after reading | Release → text took 1.16 s: the whole picture was encoded as PNG only to make the corner's small picture. | Over the 1 s budget, for nothing. | Fixed: `CaptureEncoding.preview` without encoding; 386–415 ms. |
| 2 | Minor | Shortcut | The default ⌃⇧⌘2 was chosen to sit next to ⇧⌘2, but people who moved their capture shortcuts (the user: ⌘F12, ⌘F11) find it out of line and a four-key stretch. | A default should not need explaining. | Accepted for new users; the user recorded their own. Hand-check steps now name the user's stored shortcuts. |
| 3 | Polish | `notice-code` | A long address is cut in the middle in the line. | The user cannot read all of it. | Accepted: it is on the clipboard in full. |

### Measured
| Interaction | Target | Measured | How |
|---|---|---|---|
| Release → 20 lines on the clipboard | 1 s | 386 ms (415 ms with Vision loading) | live check, `capture.read` |
| Shortcut → frozen screen | 150 ms | unchanged (same path as an area) | live check |

### Verified live
Twenty lines in order, a QR code over its caption, nothing found leaving the clipboard (live check); text and the menu item in use (the user). Not seen: VoiceOver's "Select the text" announcement, two columns, a code inside a busy picture.
