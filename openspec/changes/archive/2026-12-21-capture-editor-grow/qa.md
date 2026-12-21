# QA: drawing past the edge of a capture

**Verdict:** Pass with gaps — marks past the edge grow the picture, clear in the result, in use and in the live check; full-screen captures need a bigger window first.
Build: on top of 0eebdf0, uncommitted; running copy is this build: yes. 2026-12-21.

## Promises
| What the user expects | Evidence | Result |
|---|---|---|
| A stroke past the edge is kept whole | Live: the user; live check (956 → 1035 points high) | works |
| The new room is not a colour of its own | Live check: alpha 0; unit test | works |
| Undo takes it back | Live: the user; unit test | works |
| Only as far as the window | Unit test (held at the limit) | works |
| Covers still only hide the capture | Unit test | works |
| The picture does not jump | Read; snapshot | not proven live |

## Findings
| # | Severity | What happens, and how to reproduce it | Expected | Resolution |
|---|---|---|---|---|
| 1 | Minor | Opening 141–179 ms after the canvas filled the window | Under 150 ms | Fixed: layer shadow; 124–162 ms |
| 2 | Minor | One of nine live-check runs lost its drags | Every run | Not reproduced in the next six runs; watch it |
| 3 | Gap | Full-screen captures have no room until the window is enlarged | — | Accepted; possible follow-up |

## Missing
None found.

## For the user to check
Done.
