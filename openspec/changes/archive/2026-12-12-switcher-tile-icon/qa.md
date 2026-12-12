# QA: Larger app icon on tiles — 2026-12-12
| Promise | Evidence |
|---|---|
| Icon is clearly larger, over the picture's corner | Rendered by the real tile code, with made-up windows |
| Nothing moves when a picture arrives | Simulated: `TileViewTests` |
| Without Screen Recording one icon, in the middle | Rendered |
| Clicks and hover controls work as before | Simulated: `PointerTests` |

Verdict: pass, to be seen over real windows.
