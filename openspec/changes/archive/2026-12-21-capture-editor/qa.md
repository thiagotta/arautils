# QA: editing a capture

**Verdict:** Pass with gaps — every tool, undo, Done, Save, Pin and closing work in use; VoiceOver and two displays were not checked, and opening is at the edge of its budget.
Build: on top of 3e5cc3d, uncommitted; running copy is this build: yes. 2026-12-21.

## Promises
| What the user expects | Evidence | Result |
|---|---|---|
| Click the picture and mark it up | Live: the user; live check | works |
| Circle or underline at once | Live: the user, after the pen was added; live check | works |
| Arrows, boxes, text, crop | Live: the user; unit tests | works |
| A cover really hides | Live check: one colour under it; unit test | works |
| Undo and redo, also from the menu | Live: the user; unit tests | works |
| Done puts it on the clipboard | Live: the user pasted it; live check 72–90 ms | works |
| Save without losing the original | Live: the user | works |
| Not lose my marks by closing | Live check: ⌘W asks; Cancel keeps; Don't Copy closes | works |
| Opens quickly | Live check: 121–156 ms against 150 | works, at the edge |

## Findings
| # | Severity | What happens, and how to reproduce it | Expected | Resolution |
|---|---|---|---|---|
| 1 | Major | ⌘W with changes closed without asking when the canvas had the keyboard | Ask first | Fixed: the canvas sends ⌘W to the same question. Live check. |
| 2 | Major | The arrow was the first tool; the user mostly circles and underlines | The pen first | Fixed: Pen added and chosen. |
| 3 | Minor | Opening took 163–181 ms | Under 150 ms | Improved: the screen's pixels are read only for the first cover; now 121–156 ms. |
| 4 | Minor | The drawing time measured the handler, not the drawing (0 ms) | A real number | Fixed: measured in draw. |
| 5 | Gap | VoiceOver, Reduce Transparency, two displays | — | Not checked |

## Missing
Highlighter, step numbers, ovals, pixelate: S7 `capture-annotations`.

## For the user to check
Done.
