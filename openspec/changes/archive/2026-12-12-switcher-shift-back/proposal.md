# Proposal: ⇧ steps back on its own

## Why
Going back one window takes ⇧ and ⇥ together. While ⌥ is held and the windows are showing, ⇧ has no other job, so pressing it can step back by itself. Asked for by the user.

## What Changes
- While the panel is visible, pressing ⇧ moves the selection back by one, at once.
- ⇧⇥ still moves back by one, not two: a ⇥ that follows ⇧ within 0.3 seconds belongs to the same step.

Out of scope: choosing the key (`settings`).

## Capabilities
### Modified Capabilities
- `switcher-session`: cycling.

## Impact
`SwitcherCoordinator`, `SwitcherKeyboard`, tests, README, setup window text unchanged.
