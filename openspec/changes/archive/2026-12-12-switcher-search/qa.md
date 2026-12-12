# QA: Search windows and browser tabs

## 2026-12-12 — independent review of code, tests and snapshots
| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Major | A pasted address that ends in "/" found nothing. | Fixed; test |
| 2 | Major | ⌘A C V X Z did nothing on Cyrillic, Greek, Hebrew and Arabic layouts. | The letter the key has with ⌘ counts |
| 3 | Major | Allow… also asked about browsers the line did not name. | Only those named |
| 4 | Major | A click in the window of an input method or the on-screen keyboard would cancel. | Clicks on floating windows do not; test of the rule, not seen live |
| 5 | Minor | Two Chromium windows alike in place and title: active tab listed twice, tabs of windows left out could be found. | Fixed; tests. Windows that cannot be told apart are raised by their browser |
| 6 | Minor | An address typed from "https://" found nothing until complete. | Found at every step; test |
| 7 | Minor | Clearing the text lost a selection made before typing. | Fixed; test |
| 8 | Minor | A window found by its app did not say why. | Shows "App — title"; test |
| 9 | Minor | Allow… is out of reach of the keyboard and VoiceOver. | VoiceOver is told, and pointed to the settings. Accepted: not reachable by keyboard in the panel |
| 10 | Minor | Huge addresses slowed typing. | Cut at 500 characters; test |
| 11 | Minor | The example `vsc` in the docs does not work, as the app is called "Code". | `gc` |
| 12 | Minor | Snapshots older than the code. | Rendered again |

Decided: tabs of private windows are found, as their windows are listed; the settings say so.

## To be seen in the running app
Needs the user, because only they can allow a browser:
- the keyboard back at the same place after Escape, and in the chosen window after Return
- tabs of real browsers found and switched to, also in minimised windows and on other desktops
- the prompt naming AraUtils, and the settings following the answer
- input methods, VoiceOver, very quick ⌥⇥ S
