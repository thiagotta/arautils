# QA: ⇧ steps back on its own — 2026-12-12

| Promise | Evidence | Result |
|---|---|---|
| ⇧ moves back one, at once | Simulated: coordinator tests; key handling read | not proven live |
| ⇧⇥ moves back one, further ⇥ one each | Simulated, in both orders of arrival | not proven live |
| ⇧ held from opening backwards does nothing | Read | not proven live |
| ⇧ does nothing before the panel shows | Simulated | not proven live |

## Findings (author's own review)
| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Major | With ⇥ held, the repeat went on forward right after ⇧ stepped back. | Fixed: ⇧ stops the repeat |
| 2 | Minor | A missed modifier event could leave ⇧ remembered as down. | Fixed: read afresh when a session opens |

Verdict: pass with gaps. To try: hold ⌥, ⇥ ⇥ ⇥, then ⇧; then ⇧⇥ in one go.
