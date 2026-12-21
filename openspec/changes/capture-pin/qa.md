# QA: pinning a capture

**Verdict:** Pass with gaps — pins work in use and in the live check; VoiceOver and two displays were not checked.
Build: on top of 3e5cc3d, uncommitted; running copy is this build: yes. 2026-12-21.

## Promises
| What the user expects | Evidence | Result |
|---|---|---|
| Pin a capture from the corner | Live: the user; live check | works |
| It stays where I captured it, above my windows | Live check: same frame; the user | works |
| My app stays in front | Live check | works |
| Move, resize, actual size | Live: the user; live check (scroll 17 ms, ⌘0) | works |
| Copy it, close it with Escape or its × | Live: the user; live check (keys sent to AraUtils only) | works |
| It follows me to other desktops | Live: the user | works |
| Close them all at once | Live check; menu item | works |
| Edit it | Live: the user | works |
| Gone after quitting | Read: nothing stored | not proven live |

## Findings
| # | Severity | What happens, and how to reproduce it | Expected | Resolution |
|---|---|---|---|---|
| 1 | Major | The live check's Escape, posted system-wide, reached the app in front (Claude) instead of the pin | Check only AraUtils' windows | Fixed: keys sent to AraUtils' own process; the user was told. Journey 20. |
| 2 | Major | In the full run ⌘C and ⌘0 never reached the pin: the system's shared event source still carried ⌃⌥⌘ from an earlier check, so clicks became right-clicks | Each check independent | Fixed: checks post from a private source with no modifiers, and the ⌃⌥⌘ key too. Journey 21. |
| 3 | Gap | VoiceOver, two displays, a display removed under a pin | — | Not checked |

## Missing
Opacity (plan review 5), left out on purpose.

## For the user to check
Done.
