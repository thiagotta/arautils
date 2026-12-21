# QA: capturing text

**Verdict:** Pass with gaps — reading text and QR codes works in use and in the live check; VoiceOver was not checked.
Build: on top of 571b245, uncommitted; running copy is this build: yes. 2026-12-21.

## Promises
| What the user expects | Evidence | Result |
|---|---|---|
| Copy text I cannot select | Live: the user; live check, 20 lines exact | works |
| Lines in the order I read them | Live check; unit test for side by side | works (columns interleave, documented) |
| What a QR code says | Live check over its caption; unit test with a generated code | works |
| My clipboard is safe when there is nothing | Live check | works |
| Nothing saved, nothing sent | Unit test: no file with "Copied and saved"; Vision runs on the Mac | works |
| My own shortcut for it | Live: the user recorded ⌃⌘F12 | works |
| From the menu | Live: the user | works |
| Fast enough not to wonder | Live check 386 ms | works |

## Findings
| # | Severity | What happens, and how to reproduce it | Expected | Resolution |
|---|---|---|---|---|
| 1 | Major | Reading 20 lines took 1.16 s | Under 1 s | Fixed: no PNG for the preview |
| 2 | Minor | Hand-check steps named the default shortcuts while the user had moved them | The user's keys | Fixed in how checks are written; the user recorded their own |
| 3 | Gap | VoiceOver, two displays | — | Not checked |

## Missing
None found.

## For the user to check
Done.
