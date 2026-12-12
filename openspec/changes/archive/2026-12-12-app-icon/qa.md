# QA: Macaw icons for the app and the menu bar

**Verdict:** Pass with gaps — the user has seen the menu bar icon, normal and crossed out, and both look right. Asked to look at the app icon in Finder, Spotlight and About, the user said it looks good.
Build: 1ec131c with this change uncommitted; the running copy is this build: yes. 2026-12-12. Reviewed by the author of the change.

## Promises
| What the user expects | Evidence | Result |
|---|---|---|
| The app has the blue macaw icon | Probed: macOS returns it for the built app at 128, 32 and 16 px ; Live: the user says it looks good | works |
| No grey plate at small sizes | Probed: same pictures | works there |
| The setup window shows it | Simulated: snapshot | not proven |
| The menu bar shows the head I picked | Live: confirmed by the user | works |
| It is crossed out when switching is off | Live: confirmed by the user | works |
| VoiceOver and tooltip say the same as before | Simulated: test of the description; the tooltip code is unchanged | not proven |
| I am not asked for permissions again | Live: after the rebuild Accessibility and Screen Recording are still granted, and the switcher started | works |
| I can change the artwork later | Read: steps in the design system. Affinity's own export has not been tried | not proven |

## Findings
| # | Severity | What happens | Expected | Resolution |
|---|---|---|---|---|
| 1 | Minor | The first stand-in symbol for a missing file was not crossed out when off | Off looks off | Fixed: the old symbol pair |
| 2 | Gap | macOS does not let this session take pictures of the menu bar | — | The user looked: both states are right |

## Missing
None found.

## For the user to check
1. Look at the menu bar → the macaw head, as dark or light as the icons beside it, with a visible beak.
2. Click it → the head changes colour with the highlight, and the menu is as before. About AraUtils shows the blue macaw.
3. Find AraUtils in Finder (`build` folder) and Spotlight → the blue macaw without a grey frame.
4. Switch Accessibility off for AraUtils in System Settings → the head is crossed out and nothing beside it moves. Switch it on again → back to normal.
