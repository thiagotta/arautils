# QA: Setup says whether switching really works

**Verdict:** Pass with gaps — the states are right in tests of the layout; none has been seen in the running app. Self-reviewed by the author. 2026-12-12.

| What the user expects | Evidence | Result |
|---|---|---|
| "Ready" only when switching works | Read; Simulated (snapshots) | not proven |
| I am told that another switcher uses the same shortcut | Simulated (snapshot); its bundle id Probed | not proven |
| Nothing quits the other switcher but me | Read: only the button does | not proven |

## Missing
Other switchers with the same shortcut are not recognised. Accepted: only one default is known for certain.

## For the user to check
1. With the other switcher running, open AraUtils → its row is there. Click its Quit button → the row disappears.
