# UX: ⇧ steps back on its own

## Job
Someone overshoots by one window and wants to go back without thinking about a key combination.

## Behaviour
| Keys, with ⌥ held and the panel visible | Moves back |
|---|---|
| ⇧ | 1, on press |
| ⇧⇥ pressed as one | 1 |
| ⇧ held, ⇥ ⇥ ⇥ | 3: the first belongs to ⇧, if it comes within 0.3 s |
| ⇧ held, pause, ⇥ | 2: after a pause the ⇥ is a step of its own |
| ⇧ ⇧ ⇧ | 3 |

- Before the panel is visible ⇧ does nothing on its own, and ⌥⇧⇥ opens at the last window as today.
- Holding ⇧ does not repeat. Holding ⇧⇥ repeats as today.
- ⇧ already down when the panel appears does nothing until it is pressed again.
- After a window action, ⇧ chooses a window like any other move, so the ring returns to the accent colour.

## Alternatives considered
- **Step on release of ⇧** — no risk of a double step, but it feels late.
- **Let ⇧⇥ move two** — breaks the habit from ⌘⇧⇥.

## Budget
⇧ → ring moved: ≤ 2 frames, as for ⇥.
