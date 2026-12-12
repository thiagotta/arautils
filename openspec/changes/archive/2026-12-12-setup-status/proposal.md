# Proposal: Setup says whether switching really works

## Why
The QA review found that the setup window says "AraUtils is ready" as soon as Accessibility is allowed, even when macOS refused the ⌥⇥ shortcut. It also says nothing when another switcher is running that uses the same shortcut by default, so two switchers would answer.

## What Changes
- "AraUtils is ready" appears only when the switcher is running.
- If the shortcut is unavailable, the window says so and offers Try Again; the menu says it too.
- If another switcher known to use ⌥⇥ is running, the window says it normally uses the same shortcut and offers to quit it.

Out of scope: choosing another shortcut, which belongs to `settings`.

## Capabilities
### New Capabilities
None.
### Modified Capabilities
- `permissions`

## Impact
Setup window, menu, `AppDelegate`, `SwitcherFeature`, snapshots.
