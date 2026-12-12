# QA: Windows on other Spaces

**Verdict:** Pass with gaps — every problem found has been fixed, but nobody has yet seen it work with real windows on two desktops.
Reviewed by an agent that had not written the code. Running copy is this build: no (an older copy is open, without Accessibility). 2026-12-12.

## Promises
| What the user expects | Evidence | Result |
|---|---|---|
| Windows on other desktops and in full screen are listed | Simulated; the WindowServer census Probed, with one desktop | not proven |
| Most recent first, across desktops | Simulated | not proven |
| The label says which desktop | Simulated (tests, snapshots) | not proven |
| Choosing a window takes me there, with that window focused | Read | not proven |
| A wrong landing is corrected without fighting me | Simulated | not proven |
| Right within five seconds of wake or unlock | Read | not proven |
| Closed windows never appear | Simulated; filter Probed on 10 windows that apps keep in memory | not proven |

## Findings
| # | Severity | What happens | Resolution |
|---|---|---|---|
| 1 | Major | Focus repair pulled the user back if they left the window again within 1.2 s, also after it had landed. | Fixed: it stops for good after landing, or when the user has gone back. Tested as a sequence. |
| 2 | Major | One unanswered census removed every window on other desktops, with its place and picture. | Fixed: asked twice, then everything is kept and retried. Catalog part tested. |
| 3 | Major | A slow scan that was waiting swallowed urgent ones, so recency could be wrong after a quick switch. | Fixed: `EarliestTimer`, tested. |
| 4 | Major | On an empty desktop, a window elsewhere counted as focused, and choosing it did nothing. | Fixed and tested. |
| 5 | Major | Focus repair was skipped when the catalog was behind. | Fixed: asked again at the commit. |
| 6 | Minor | Palettes on another desktop were searched for again and again. | Fixed: their elements are remembered. |
| 7 | Minor | A hung app could delay the next switch by about two seconds. | Reduced: focus checks have their own queue, and an app that does not answer is not asked again. |
| 8 | Minor | Windows minimised or hidden on another desktop before launch are missing. | Accepted and written down in `ux.md`; showing the app again now triggers a scan. |
| 9 | Minor | A busy app's moved window kept its old label. | Fixed and tested. |
| 10 | Minor | Repair stops if a third app is in front for a moment. | Accepted: better than taking focus from the user. |
| 11 | Minor | The census was not measured by the app. | Fixed: logged each time. |
| 12 | Minor | Found while fixing: an app that could never be observed was scanned five times a second for ever. | Fixed: retries are limited. |

The setup window can say "AraUtils is ready" when ⌥⇥ could not be registered, and nothing warns that another switcher uses the same shortcut. Handled in the change `setup-status`.

## Missing
- Behaviour with "When switching to an application, switch to a Space with open windows" turned off.
- Stage Manager, and two displays compared with the numbers in Mission Control.

## For the user to check
Run `scripts/run.sh`, quit other switchers, allow Accessibility, and add a second desktop in Mission Control.
1. Put one window of an app on each desktop. From Desktop 1 choose the other one and type at once → the letters land in it.
2. Switch to Desktop 2, then at once ⌘⇥ back → you stay back.
3. Go to an empty desktop, hold ⌥⇥, choose the first tile → it takes you there.
4. Enter and leave full screen, then open the switcher → nothing is missing and the order is the same.
5. Sleep, unlock, wait five seconds, open the switcher → list and labels are right.
