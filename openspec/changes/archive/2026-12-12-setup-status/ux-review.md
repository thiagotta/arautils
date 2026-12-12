# UX review: Setup says whether switching really works

## Plan review — 2026-12-12
| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Minor | A warning about another switcher could nag someone who gave it another shortcut. | Shown only inside the setup window, which never opens for this alone; the text says "normally". |

## Screen review — 2026-12-12
Snapshots reviewed: onboarding-no-shortcut (dark), onboarding-other-switcher (light). No findings. Try Again is prominent and the other switcher's Quit button plain; snapshots draw both the same, so this was checked in the code.

Not verified live: the row disappearing when the other switcher quits, and Try Again.
