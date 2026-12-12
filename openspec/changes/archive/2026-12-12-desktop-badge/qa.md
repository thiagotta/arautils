# QA: Desktop badge — 2026-12-12
| Promise | Evidence |
|---|---|
| Blue screen with the number, only for windows on another desktop | Rendered by the real tile code with made-up windows; which windows: `SpacesTests` |
| Tooltip and VoiceOver say "Desktop 2" | Simulated: `TileViewTests`, `SpacesTests` |
| Fits beside a state badge on the narrowest tile | Simulated: `TileViewTests` |
| Left out when it does not fit | Read |

Verdict: pass, to be seen over real windows.
