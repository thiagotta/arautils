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
