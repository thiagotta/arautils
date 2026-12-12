# QA: Settings — 2026-12-12

Reviewed twice by an independent agent that read the code without the author's conclusions. The second pass did not cover the layout, which changed to tabs meanwhile.

## Promises
| Promise | Evidence | Result |
|---|---|---|
| A recorded shortcut replaces ⌥⇥ and works with any modifiers held | Read; rules simulated | not proven |
| Every way out of recording gives back the old shortcut and macOS' own | Simulated: recorder tests | not proven live |
| Shortcuts that cannot work are refused with a reason | Simulated | not proven live |
| While recording, macOS lets go of ⌘⇥ and ⌘Space | None | not proven |
| Leaving out minimised, hidden and other-desktop windows | Simulated | not proven live |
| Size and delay | Simulated; sizes rendered | not proven live |
| Choices survive a restart | Simulated with a real preferences file | not proven live |
| Start at login, and the approval message | None: would change the user's login items | not proven |
| Hidden icon, and the ways back | Read | not proven |
| Tabs, and the window fitting each page | Rendered as a real window, offscreen | looks right |

## Findings
| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Major | Recording could start in a window that gets no keys, with no way out. | Fixed: needs the window in front, ends when the app loses focus; tests |
| 2 | Major | Keys inside the switcher could belong to macOS with other modifiers. | Fixed: the window says which |
| 3 | Major | A shortcut macOS takes later failed silently. | Fixed: warning, shown at launch and whenever settings open |
| 4 | Major | Starting with a hidden icon showed nothing. | Fixed: opens settings, except at login |
| 5 | Major | A failed return to the old shortcut left a dead switcher that looked fine. | Fixed: switching is shown as off |
| 6–8 | Minor | Messages outlived their cause; ⌘W, ⌘Q and ⌘, did nothing while recording. | Fixed; tests |
| 9 | Minor | The ⇧ variant was not checked. | Fixed; test |
| 10 | Minor | The key still held could open the switcher. | Fixed: waits for the key to come up; test |
| 11–13 | Minor | Impossible key codes accepted; a wrong hint with no delay; a low display cut the footer off. | Fixed; tests, snapshot |
| 14 | Minor | Everyday shortcuts such as ⌘C were accepted. | Fixed; test |

Known limit: another app using the same shortcut cannot be detected.
Not covered by tests: going back to the old shortcut after a refusal, and what opens at launch.

## To try in the real app
`references/journeys.md`, section Settings.

## Verdict
Pass with gaps: nothing known to be broken, nothing seen live yet.
