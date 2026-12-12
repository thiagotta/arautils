# UX review: Window switcher foundation

## Plan review — 2026-12-12
Reviewed: proposal.md, the six delta specs, design.md and tasks.md against ux.md.

| # | Severity | Finding | Why it matters | Resolution |
|---|---|---|---|---|
| 1 | Major | "Select the second window" assumed the first window always has focus. From the desktop, Spotlight, or an unlisted window (a palette, an agent's window), ⌥⇥ would skip the window the user most recently used. | Breaks the most common use, "take me back", exactly when focus has wandered. | Fixed: `switcher-session` now selects the first window when it does not have focus; `window-catalog` tracks whether a listed window has focus; design decision 5 and task 4.1 updated. |
| 2 | Major | The panel never becomes key, so VoiceOver would say nothing while the user cycles. | The switcher would be unusable with a screen reader. | Fixed: new `switcher-panel` requirement to announce the selection; task 7.2 added; copy defined in ux.md. |
| 3 | Minor | ⌥← / ⌥→ would stop working if ⇧ happened to be held from a backward step. | Inconsistent input for no reason. | Fixed: shift variants are session keys too (spec, design decision 2). |
| 4 | Minor | Badge labels used British spelling, unlike macOS's own "Minimize". | Inconsistent with the system. | Fixed in ux.md copy. |
| 5 | Minor | ⌥⇥ is taken from every app (some editors use it) with no way to change it yet. | Could surprise users of those apps. | Accepted for this change; customisable shortcuts and per-app exceptions are on the roadmap (`docs/roadmap.md`). |
| 6 | Polish | Tiles show a placeholder slot until thumbnails ship, which can look unfinished. | First impression of this iteration only. | Accepted: keeps the grid stable for the next change; the large app icon makes the slot read as intentional. |

Open after review: none blocking. Items 5 and 6 are accepted trade-offs.

## Screen review — 2026-12-12
Build: first implementation of `switcher-foundation`. Snapshots reviewed from `scripts/ux-snapshots.sh`:
`switcher-{empty,one,five,fourteen,forty,overflow}-{light,dark}.png`, `onboarding-{needed,granted}-{light,dark}.png`.

| # | Severity | Screen | Finding | Why it matters | Resolution |
|---|---|---|---|---|---|
| 1 | Major | onboarding | The window showed the generic system icon because the app had no icon. | First thing a new user sees; reads as unfinished and untrustworthy next to a permission request. | Fixed: app icon drawn by `scripts/make-app-icon.swift`, bundled as `AppIcon.icns`. |
| 2 | Minor | onboarding-needed | The reason text wrapped into a narrow three-line column beside the button, and the status symbol sat at the top of the row. | Hard to read; looked accidental. | Fixed: text takes the remaining width, row is vertically centred. |
| 3 | Minor | five-light | Fixture icons rendered as dashed placeholders on the first pass (Icon Services loads lazily). | Tooling only, but a reviewer could not judge the tile. | Fixed: the runner warms icons before capturing. The real app warms icons when an app is first tracked. |
| 4 | Minor | all selected tiles | The accent ring shows small notches at the corners in offscreen renders. | Would look unpolished if it also happens on screen. | Open: likely an artefact of offscreen rendering of continuous corners with a border. Check in the running app; if real, draw the ring with a shape layer. |
| 5 | Minor | onboarding | The row button is labelled "Open System Settings" but the first click shows the system's own Accessibility prompt, which then offers that same button. | Slight mismatch between label and first result. | Accepted: the system prompt is what adds arautils to the Accessibility list; later clicks open the pane directly. |
| 6 | Polish | all tiles | With no thumbnails yet, the large icon and the small label icon repeat each other. | Redundant in this iteration only. | Resolved by `switcher-thumbnails`. |

What works and should be kept: rows are balanced and centred (14 windows → 5/5/4); tile size steps down cleanly at 40 windows; selection is unmistakable in both appearances; truncation holds the grid; state badges are legible at the smallest tile size; the empty state reads as intentional.

### Measured
Not measured. The latency budgets need a live session; `PerfSpan` logs `switcher.trigger`, `switcher.present`, `switcher.select` and `switcher.commit` in milliseconds to the `perf` log category for that purpose.

### Verified live
- The signed bundle launches as a menu-bar app with no Dock icon and shows the onboarding window when Accessibility is missing.
- All four private symbols resolve on macOS 26.6 (`--diagnose`).

### Not verified
These need a person to grant Accessibility to the built app, which could not be done in the authoring session:
- Summon, cycle, commit and cancel with real windows; quick tap without a flash; keys not leaking to the front app.
- Catalog updates as windows open, close, minimise, retitle; MRU order after real focus changes.
- The focus sequence for another app's window, a same-app window, a minimised window and a hidden app.
- Liquid Glass over real content, the panel above a full-screen app, multi-display placement.
- Reduce Transparency, Increase Contrast and VoiceOver announcements.
- The four latency budgets.

### Deferred
- Finding 4 → check during live verification; fix in `switcher-thumbnails` if confirmed.
