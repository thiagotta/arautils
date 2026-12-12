# QA: More shortcuts, ⌘⇥ and exceptions — 2026-12-12

Reviewed by an independent agent that read the code without the author's conclusions, then again after the fixes. The fixes for 8 and 9 were not reviewed again.

## Promises
| Promise | Evidence | Result |
|---|---|---|
| Shortcuts for the active app and this screen | Simulated | not proven live |
| ⌘⇥ opens AraUtils and not the macOS switcher | Simulated; the numbers of the shortcuts were read from macOS | not proven live |
| ⌘⇥ is back after quitting | Simulated | not proven live |
| ⌘⇥ is back within a second after a crash or force quit | Live: the helper ends with AraUtils, but it had nothing to give back | not proven |
| Exceptions: windows left out, shortcuts off | Simulated | not proven live |
| The menu says when shortcuts are off or unavailable | Read | not proven live |
| Settings screens | Rendered | looks right |

## Findings
| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Major | ↺ could give two rows the same shortcut. | Fixed: same rules as recording; test |
| 2 | Major | A second copy erased the mark used to recover after a crash. | Fixed: only the owner clears it; test |
| 3 | Major | A refused optional shortcut stayed off in macOS too. | Fixed: given back; test |
| 4 | Major | Nothing noticed when macOS' shortcut came on again. | Fixed: checked when an app comes to the front, on waking, and in settings; tests |
| 5 | Minor | Losing an optional shortcut was silent outside settings. | Fixed: menu line, and settings open at launch |
| 6 | Minor | Optional rows could not be edited while switching was off. | Fixed |
| 7 | Minor | Possible use of freed memory when letting go of the shortcuts. | Fixed: the watcher lives as long as its thread |
| 8 | Minor | A shortcut that became macOS' own later was not checked. | Fixed; test |
| 9 | Minor | With switching off, the rows looked as if they worked. | Fixed: notice with the reason; rendered |

The live check failed now and then on "The app in front is still in front". In 45 runs with timing, every change of app came within 0.1 s of a click or key press: the Mac was in use. The check now tells the two apart.

Known limit: if AraUtils hangs instead of ending, ⌘⇥ does nothing until it is force quit.
Without tests: `SwitcherFeature`, `SwitcherKeyboard`, `GuardProcess`, `ScreenLocator`.

## To try in the real app
`references/journeys.md`, sections "Shortcuts of macOS" and "More shortcuts and exceptions".

## Verdict
Pass with gaps: no open finding, nothing seen live except the helper starting and ending.
