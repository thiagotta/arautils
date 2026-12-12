# UX review: Never be silently off

## Plan review — 2026-12-12
Reviewed: proposal.md, specs, design.md, tasks.md against ux.md.

| # | Severity | Finding | Why it matters | Resolution |
|---|---|---|---|---|
| 1 | Major | The old heading, "Set up AraUtils", does not say anything is wrong. Bringing the window forward alone would not answer "is it working?". | The user has to read the rows to find out the app does nothing. | Fixed: the heading states the state (ux.md copy, spec). |
| 2 | Minor | Opening the app again when everything is allowed shows a window nobody strictly needs. | Slight interruption. | Accepted: the user asked for the app; doing nothing looks broken. |
| 3 | Minor | While off, pressing ⌥⇥ still does nothing visible. | It is when some users notice. | Accepted: launch, reopen and the icon cover it without taking a shortcut from other apps. |

Open after review: none.

## Screen review — 2026-12-12
Snapshots reviewed: onboarding-needed-help (light), onboarding-granted (dark), menubar-off-on (light and dark).

| # | Severity | Screen | Finding | Why it matters | Resolution |
|---|---|---|---|---|---|
| 1 | Blocker | Screen Recording button (live) | System Settings opened over the system prompt the same button had just requested. AraUtils was not added to the list, and the only familiar name there was Claude. | The permission could not be granted, and the user could have allowed the wrong app. | Fixed: the first click shows only the system prompt; later clicks open the pane. |
| 2 | Major | Accessibility (live) | The entry looked switched on, but macOS had it tied to an earlier build's signature and did not apply it. | The user believes it is done while the switcher stays off. | Fixed: the heading stays "Window switching is off", and the row explains how to replace the entry. |

What works and should be kept: the heading alone answers "is it working?"; the crossed-out icon is distinct at menu bar size in both appearances.

### Not verified
- That the setup window comes to the front at launch and on reopening, and that the Screen Recording prompt is now visible: these need the new build running with its permissions reset by the user.
