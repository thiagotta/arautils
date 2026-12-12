# UX review: A permission screen that tells the truth

## Plan review — 2026-12-12
Written from the user's report of using the real window. Open after review: none.

## Screen review — 2026-12-12
Snapshots reviewed: onboarding-needed (light), onboarding-restart (dark).

| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Major | The earlier review missed that one button was blue and the other grey: offscreen renders draw every button as in an inactive window, so prominent buttons look plain. | Both rows now share one button style in code. Button emphasis is added to the screen checklist as something to check live or in code, not in snapshots. |

### Not verified
With real permissions: the prompt after clearing a stale entry, the check mark within two seconds, and Restart.
