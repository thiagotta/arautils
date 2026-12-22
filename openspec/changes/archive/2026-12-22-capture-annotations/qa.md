# QA: capture-annotations

**Verdict:** Pass with gaps — the five tools draw, number, dim and pixelate as promised in the real editor, and the user confirmed it by hand, the hold menu included; VoiceOver and Increase Contrast were not seen.
Build: 8ff3244 plus this change's uncommitted sources, debug build; the live check ran inside the build under test. 2026-12-21.

## Promises
| What the user expects | Evidence | Result |
|---|---|---|
| H, then drag: a highlight that keeps text readable | Live (key posted to AraUtils, drag on a full-screen capture); Simulated (result test: the bar stays black, page under it yellowish) | works |
| O: ovals, Shift circles | Live (user, 2026-12-22: Oval from the Box button's menu); Shift: Simulated | works |
| N and clicks: 1, 2, 3…; after deleting one, the next is one higher than the highest | Live (two clicks gave 1 and 2); Simulated (deletion) | works |
| S: spotlight dims the rest, marks stay bright | Live (added on a real capture); Simulated (result: inside unchanged, outside half bright, box not dimmed) | works |
| X: blocks where the name was, also in what is copied | Live (copied PNG: a block is one colour); Simulated | works |
| Shared buttons show the last tool chosen, menu of both | Live (H made the pen's button show the highlighter; user held Box and chose Oval) | works |
| Spotlight, pixelate stay on the capture, never grow it | Simulated | not proven live |
| Drawing stays smooth | Live: median under 1 ms per drawing on a full screen | works |
| Older marks and checks unchanged | Live: the full editor check passes; 556 unit tests | works |

## Findings
| # | Severity | What happens, and how to reproduce it | Expected | Resolution |
|---|---|---|---|---|
| 1 | Minor | A box drawn before a cover now shows over it (covers draw first). | Either is defensible | Kept; noted in the screen review. |

## Missing
None found beyond the gaps below.

## For the user to check
1. Capture, click the picture, hold the Box button → a menu with Box and Oval; choose Oval and drag → an oval, and the button shows an oval.
2. Press H and drag along a line of text; press N and click three times → a readable yellow-tinted line (pick yellow first) and discs 1, 2, 3.
3. Press S and drag round one area; press X and drag over a name; ⌘↩ and paste in Preview → the rest dimmed but your marks bright; blocks where the name was.

## User check
2026-12-22: the user ran steps 1–3 by hand and reported that everything works.
