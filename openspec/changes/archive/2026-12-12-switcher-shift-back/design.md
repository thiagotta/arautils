# Design

`ModifierWatcher` already reports every modifier change, so no new key is captured. `SwitcherKeyboard` turns the press of ⇧ during a session into `onStepBack`; a release, or ⇧ that was down before the session, reports nothing.

`SwitcherCoordinator.stepBack()` moves back when the panel is visible and remembers the time. `trigger(.backward)` within 0.3 s of it, the first one only, is taken as the same step. The order of the two cannot be relied on: the tap and the shortcut arrive by different routes, so ⇥ may be handled first. A step back by ⇥ therefore absorbs a ⇧ that arrives within 0.05 s after it.

## Risk
⇧ pressed to type ⇧⌥ shortcuts of other apps while the switcher is visible moves the selection. The switcher is open, so this is what the user is looking at.
