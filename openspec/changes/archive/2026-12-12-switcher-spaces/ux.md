# UX: Windows on other Spaces

## Job
Someone working across desktops and full-screen apps wants to get to a window without remembering where they left it.

## Moments that matter
1. **Trust.** The window is in the list, in the place its recency says, wherever it lives.
2. **No surprise.** They can tell that choosing it will slide to another desktop.
3. **Landing.** The window they chose is the one that has focus when the slide ends.

## Flow
States are unchanged. Order stays most recently used across all Spaces; tiles are not grouped by desktop.

Unhappy paths
- **Window on a Space not visited since AraUtils started, and the app will not describe it:** not listed until the Space is visited. Never shown as an unnamed tile.
- **Closed windows that apps keep in memory:** never listed.
- **macOS focuses another window of the app after the slide:** corrected once or twice within about a second, unless the user has clicked or moved on.
- **Space changes while the switcher is open** (for example a three-finger swipe): tiles stay exactly as they are; every window still exists, so nothing leaves the list.
- **Window moved to another desktop while the switcher is open:** the label is right the next time it opens.
- **Window moved to another desktop in Mission Control, without changing desktop:** macOS does not announce it, so the label can be missing the first time the switcher opens. Choosing the window still lands on it.
- **Window minimised, or its app hidden, on another desktop before AraUtils started:** until it is shown again it cannot be told from a closed window, so it is listed only if its app mentions it.

## Surface
- **Desktop label:** capsule in the slot's top-trailing corner, 18 pt high, badge fill and outline, white 10 pt semibold text, 6 pt side padding: "Desktop 2". Same name as in Mission Control, so it needs no learning.
- **Narrow slots:** when the label does not fit beside a state badge, it shortens to the number.
- Only windows on another, ordinary desktop have it. The current desktop has none, so with one desktop nothing changes.
- **Full-screen windows** keep the full-screen badge and get no label: they are their own Space.

Tokens added to the design system: desktop label (type 10 semibold).

## Input
Unchanged.

## Motion
None of ours. The desktop slide is the system's.

## Copy
| Where | Text |
|---|---|
| Label | Desktop 2 |
| Label, narrow | 2 |
| VoiceOver | Mail, Inbox, Desktop 2, 3 of 9 |

## Budgets
| Interaction | Target | Measured by |
|---|---|---|
| Summon | unchanged; no Space query on the summon path | `switcher.trigger` |
| Space census, all Spaces | ≤ 10 ms, off the main thread | `windows.census` |
| Commit → window on another Space has focus | ≤ 1.5 s including the slide | log |

## Alternatives considered
- **Number only** — a bare "2" on a window looks like an unread count.
- **Group tiles by desktop** — breaks the order users rely on: the previous window must always be one press away.
- **Dim windows on other desktops** — reads as disabled, and hurts thumbnails.
- **Current Space only, as a setting** — belongs with the other filters in `settings`.
