# QA: acting on a capture from the corner

**Verdict:** Pass with gaps — dragging out, through the switcher and into Finder, and every button were seen working; a drop into Mail or Messages, and VoiceOver, were not checked.
Build: on top of d89ddd0, uncommitted; running copy is this build: yes. 2026-12-16.

## Promises
| What the user expects | Evidence | Result |
|---|---|---|
| Drag the capture into a folder | Live: the user, into Finder; live check drop | works |
| Drag it into a window through ⌥⇥ | Live: the user | works, after finding #1 |
| Drag it into Mail or Messages | Simulated: PNG data on the same pasteboard item | not proven |
| Save, Copy, Show in Finder, Delete, Close | Live check (Save, Delete, Show in Finder offered); unit tests for every combination | works; Finder opening not seen |
| It stays while I look at it or drag it | Live check | works, after finding #2 |
| The app I was in keeps the keyboard | Live check: no activation notifications on a click | works |
| Nothing written unless I save or drop | Live check: folder empty after a drop and a cancelled drag | works |
| Delete leaves what I copied since | Unit test | not proven live |

## Findings
| # | Severity | What happens, and how to reproduce it | Expected | Resolution |
|---|---|---|---|---|
| 1 | Blocker | Drag the picture, press ⌥⇥: no switcher | The switcher, as for drags from other apps | Fixed (design decision 9); a live check step catches it |
| 2 | Major | Drag the picture slowly, cancel after 2 s: the picture is gone | It stays | Fixed (decision 10) |
| 3 | Major (the check, not the app) | The live check released uncancelled drags over whatever window lay there, and test pictures reached Affinity | Drags of a check end over its own windows | Fixed in the check; the user was told |
| 4 | Gap | Mail, Messages, VoiceOver, two displays | — | Not checked |

## Missing
None found. Keyboard access to the buttons was weighed and left out on purpose (plan review #3).

## For the user to check
Done: the corner, Finder, and the switcher during a drag.
