# UX review: editing a capture

## Plan review — 2026-12-21
Reviewed: proposal.md, specs (capture-editor), design.md and tasks.md against ux.md.

| # | Severity | Finding | Why it matters | Resolution |
|---|---|---|---|---|
| 1 | Major | ux.md did not say what happens to the original capture after editing. | A user who saved a capture and then edits it may fear losing the original, or expect it replaced. | Fixed: the original stays as it was; the edited one is a new capture (spec "Getting the result out", ux.md Flow). |
| 2 | Major | Escape had three meanings (drop draft, deselect, close) without an order. | An Escape meant to drop a shape would close the window. | Fixed: ordered in ux.md's input table and in the "Closing" spec; closing with changes asks. |
| 3 | Major | The Arrow tool opens chosen, but the pointer on the canvas did not say which tool is active. | A drag that draws when the user meant to move. | Fixed: the segmented control shows the tool in the accent colour; pointer is a crosshair for drawing tools, an arrow for Select, an I-beam for Text (task 2.2). |
| 4 | Minor | Letter shortcuts for tools depend on the keyboard layout. | On some layouts the letters move. | Accepted: buttons and help show them; the window must be in front. |
| 5 | Minor | No way to resize a shape. | Redrawing is slower than dragging a handle. | Accepted: out of scope, named in the proposal. |
| 6 | Polish | The subtitle is easy to miss after Copy. | The user may copy twice. | Accepted: Done closes and the corner confirms; Copy leaves the window for more. |

Checked: every state of the flow has a scenario; snapshots per tool, crop and selection are in tasks; budgets have a measurement; the Edit menu is specified because it is visible.

Open after review: none that blocks.

### Amendment — 2026-12-21, after use
| # | Severity | Finding | Why it matters | Resolution |
|---|---|---|---|---|
| 7 | Major | The user's own use: most captures are marked by circling or underlining, which the Arrow and Box do badly. | The first drag should do what is wanted most. | Fixed: Pen (P) added and chosen at first; Shift makes a straight underline. Freehand moved from S7. |

This review was done by the session that wrote the plan, not by a second pair of eyes.

## Screen review — 2026-12-21
Seen: snapshots `editor`, `editor-cropped`, `editor-cropping`, `editor-typing`, light and dark; the live app, by the user, including the pen added after review.

| # | Severity | Finding | Why it matters | Resolution |
|---|---|---|---|---|
| 1 | Major | The toolbar's output buttons and Done went into the » overflow at the smallest window. | Done, the main way out, hidden. | Fixed: title hidden, colours as an image-only popup, buttons grouped; minimum 820 × 360 after the pen joined. Re-captured. |
| 2 | Major | The arrow opened chosen; the user mostly circles and underlines. | The first drag did not do what was wanted most. | Fixed: Pen, chosen at first (amendment 7). |
| 3 | Minor | `pencil.tip` read as a letter at toolbar size. | The tool was hard to recognise. | Fixed: `pencil`. |
| 4 | Gap | Glass toolbar in dark and the accent Done button do not draw off screen. | — | Seen live by the user: looks right. |

Measured: opens in 121–156 ms (budget 150; one run of six over, the first window of a fresh process); drawing under 1 ms; Done to clipboard 72–90 ms (budget 300).
Not verified: VoiceOver, Increase Contrast, Reduce Transparency, two displays.
