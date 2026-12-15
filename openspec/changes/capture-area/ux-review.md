# UX review: Capture an area, a window or the screen

## Plan review — 2026-12-14
Reviewed: proposal.md, the five delta specs, design.md and tasks.md against ux.md.

| # | Severity | Finding | Why it matters | Resolution |
|---|---|---|---|---|
| 1 | Major | The overlay was to appear only once the picture was there. A drag begun in the first 100 ms would have gone to the app below. | A quick user moves a window or selects text instead of capturing. | Fixed: a clear overlay takes the pointer at once (ux.md, design decision 2, scenario "Quick hand", tasks 1.2 and 2.3). |
| 2 | Major | "Try again" was the only advice when a capture fails. After the permission is revoked it fails every time. | A dead end. | Fixed: the message says where to check the permission. |
| 3 | Major | The settings spec refuses ⇧ in every shortcut, and the defaults ⌘⇧1 and ⌘⇧2 have it. | The user could not record the default again. | Fixed: that rule is now about the switcher; captures have their own. |
| 4 | Minor | "Only saved leaves the clipboard alone" contradicted "copied instead when saving fails". | Two specs, two behaviours. | Fixed: the exception is named. |
| 5 | Minor | An area cannot be selected by keyboard. | Every action should have a keyboard way. | Accepted for this change: the full screen has one. Follows in `capture-precision`. |
| 6 | Minor | Keys typed before the picture is there, aimed at under 150 ms, reach the app in front. | Escape pressed at once does not cancel. | Accepted: taking the keyboard earlier may close the menu someone wants to capture. Look at it again with the times from task 1.2. |
| 7 | Minor | A window is captured again on the click, so it may differ from the frozen picture. | Not quite "what you saw". | Accepted: otherwise covered windows would be incomplete. |
| 8 | Polish | Nothing on the overlay says that Space chooses a window. | Hard to discover. | Same as in macOS; it is in the documentation and in the VoiceOver label. Look at it again in use. |

Open after review: none that blocks. 5 to 8 are accepted as described.

This review was done by the session that wrote the plan, not by a second pair of eyes.

## Measured in the live check — 2026-12-14
`scripts/live-check.sh capture`, debug build, built-in display (1470 × 956 pt at 2×), with AraUtils' own Screen Recording. Keys and pointer were handed to the overlay by the check, not pressed by a person.

| Budget | Target | Measured (median of 10) |
|---|---|---|
| Shortcut → clicks are ours (`capture.ready`) | ≤ 16 ms | 4 ms |
| Shortcut → frozen picture on screen (`capture.summon`) | ≤ 150 ms | 54 ms |
| Release → overlay gone (`capture.dismiss`) | ≤ 16 ms | 3 ms |
| Release → area on the clipboard (`capture.deliver`) | ≤ 300 ms | 44 ms (300 × 200 pt) |
| Full built-in display captured and delivered | ≤ 300 ms | 187 ms |

Also seen: the keyboard is taken only with the picture; the app in front stays active as macOS sees it; crosshair for an area, arrow for a window; other keys and ⌘Q do nothing; the selection shows the frozen pixels undimmed; the clipboard has exactly those pixels, pasted at their size in points; the confirmation is not in the next capture (5 of 5); "only saved" leaves the clipboard alone; a covered window is captured whole without its shadow.

Deviation: the crosshair appears with the picture (about 50 ms), not at once as `ux.md` asks. Until then the pointer keeps its shape. Minor.

Not yet seen: the screen review proper (gate 3), VoiceOver, two displays, a full-screen app, pasting into Mail, Slack and Preview, the Desktop as folder, Shottr at the same time, a real key press and drag by a person.

## Screen review — 2026-12-14
Seen: the snapshot gallery (overlay waiting, dragging with the size label at every edge and inside, window chosen, both contrast settings, light and dark; every confirmation and problem in the corner; the Capture settings page in eight states) and the real app: the user captured a window and the full screen and found the screens good. The measured budgets are above.

| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Minor | The crosshair comes with the picture, about 50 ms after the shortcut, not at once. | Accepted: macOS lets an app that is not active set the pointer only once its panel has the keyboard. |
| 2 | Minor | The fixture previews in the corner showed scraps of the fake screen. | Fixed in the fixtures; the real previews are of the capture. |
| 3 | Polish | The example refusal wrote ⌘⇧4 where macOS writes ⇧⌘4. | Fixed. |
| 4 | Polish | Nothing on the overlay says Space chooses a window (plan finding 8). | Still open, as in macOS; documented and in the VoiceOver label. Look again after some use. |

Seen by the user also: capturing over a full-screen app. Not seen: VoiceOver (left for later by the user), two displays (none at hand).

This review was done by the session that built the change; the user looked at the real screens.
