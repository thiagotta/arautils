# UX review: Thumbnails, pointer and key repeat

## Plan review — 2026-12-12
Reviewed: proposal.md, the four delta specs, design.md and tasks.md against ux.md.

| # | Severity | Finding | Why it matters | Resolution |
|---|---|---|---|---|
| 1 | Major | The plan captured the focused window in the background to keep the cache warm. Every focus change would light the system's screen-recording indicator. | A utility that appears to record the screen all day breaks the Quiet and Honest principles and invites distrust. | Fixed: captures run only while the panel is visible (spec requirement, design decision 3, task 2.1). The cost, an icon shown briefly the first time a window appears, is accepted. |
| 2 | Major | Hover-selects had no dead zone. A stray trackpad touch while cycling with the keyboard would move the selection to wherever the pointer happened to be, and releasing ⌥ would switch to the wrong window. | Wrong window focused is the worst failure a switcher has. | Fixed: the pointer must travel 12 pt after the panel appears before hover selects (spec scenario, ux.md, design decision 5). |
| 3 | Minor | Clicking outside cancels but the click also reaches whatever is underneath. | Could trigger an unintended action in the app below. | Accepted: matches Spotlight; swallowing it needs an active event tap, which the foundation deliberately avoids. Revisit with `switcher-actions`. |
| 4 | Minor | Screen Recording only takes effect after a restart, which is easy to miss. | The user grants it and sees no change. | Addressed in copy: the row says previews appear the next time arautils starts. macOS's own "Quit & Reopen" prompt covers the common path. |
| 5 | Polish | No cross-fade when a thumbnail replaces an icon. | A pop can feel abrupt on a cold cache. | Accepted per the Instant principle; reconsider only if it reads as flicker in live use. |

Open after review: none blocking.

## Screen review — 2026-12-12
Reviewed: 26 renders from `scripts/ux-snapshots.sh` (switcher with and without thumbnails, onboarding; light and dark). Inspected closely: thumbs-one, thumbs-five and thumbs-forty in light, thumbs-fourteen in dark, onboarding-needed in light, onboarding-granted in dark.

| # | Severity | Surface | Finding | Why it matters | Resolution |
|---|---|---|---|---|---|
| 1 | Major | thumbs-fourteen-dark | State badges used the label colour, so in dark mode they were white on white over light windows and disappeared. | Minimised and full-screen windows were indistinguishable from ordinary ones. | Fixed: one dark badge with a white outline in both appearances; re-rendered and legible on light, dark and empty slots. |
| 2 | Minor | all selected tiles | The selection ring had notched corners (finding 4 of the foundation review). | Looked unpolished. | Fixed: circular corners on the tile; re-rendered without notches. |
| 3 | Minor | onboarding | "Live preview" promised moving pictures; thumbnails are stills. | Breaks the Honest principle. | Fixed: "Shows a picture of each window". |
| 4 | Minor | thumbs-forty | Titles on the narrowest tiles truncate after about eight characters. | Similar titles can look alike. | Accepted: the picture and icon carry recognition at that density, and the full title is announced to VoiceOver. |
| 5 | Polish | thumbs-fourteen | Badges cover the window's own close/minimise/zoom buttons. | None: those are not interactive in a picture. | Accepted. |

What works and should be kept: thumbnails keep their proportions and nothing is cropped; hairline outlines hold white windows apart from a light panel; tiles without a picture still read as deliberate; "Optional" is clear at a glance.

### Not verified
These need a person to grant Accessibility and Screen Recording:
- Real captures: that they arrive, update, and stay within the 600 ms and 2 ms budgets; that the recording indicator is off when the switcher is closed.
- Pointer hover, the 12 pt dead zone, click to switch, and click outside on the real panel.
- Key repeat with the user's own settings, and that it stops on release.
- Everything listed as not verified in the foundation review.
