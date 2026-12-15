# UX: window switcher polish

## Job
Someone switching windows sees where something is waiting, reaches every running app, and can take a file along.

## Moments that matter
1. Scan: the badge is seen without looking for it, and nothing else becomes louder.
2. Drag: the switcher works with one hand on the trackpad and the other on ⌥⇥.

## Flow
| State | What the user sees | Leaves by |
|---|---|---|
| Showing, an app has a badge | Red capsule on the icon of that app's first tile | as before |
| Badge changes while showing | Capsule appears, changes or goes; nothing moves | – |
| Searching for an app without windows | Its tile after those of windows: icon in the middle, name | Return → as a click in the Dock: the app comes forward and usually opens a window |
| Dragging, switcher opens | Tiles as usual; pointing selects, no window buttons | ⌥ up → window in front, the drag goes on · Escape → switcher goes, and the drag is cancelled · Escape after ⌥ up → drag cancelled, its window comes back |
| Dragging files over an app that opens them | Pointer with + | Drop → switcher goes, the files open there |
| Over one that does not, or no file | Pointer without + | Drop → nothing happens, the switcher stays |

Unhappy paths: the Dock gives no answer → last known badges; an app quits → its tile goes; the app refuses the file → beep.

## Surface
- Badge: capsule 16 pt high, at least 16 pt wide, `systemRed`, white 10 pt semibold text, at the top right corner of the app icon and 4 pt beyond it. Up to four characters; more than 999 is "999+", another long text is "•". Only on the first tile of each app: it belongs to the app, and repeated it would be noise.
- Tile of an app: the icon in the middle of the slot (56%), no picture, no placeholder, name below in the secondary colour. Square-ish slot (aspect 1.2).
- Order: windows, then apps, the one used last first.

Tokens added: `color.countFill`, `type.count`.

## Input
| Input | Result |
|---|---|
| Return, ⌥ up or click on an app | As a click in the Dock |
| H, Q on an app | Hide, quit |
| W, M, F on an app | Beep; there is no window |

## Motion
None.

## Copy
| Where | Text |
|---|---|
| Settings, Windows to Show | Apps without windows · At the end of the list. A search finds them either way. |
| VoiceOver | "Mail, 3 new items, …" · "Mail, Badge !, …" · "Notes, App, …" |

## Budgets
Summoning does no IPC. Reading the Dock: in the background, aim under 50 ms; shown when it arrives, from the last time until then.

## Alternatives considered
- Listing apps without windows from the start — Finder and a few others would always take the space of windows.
- Badge on every tile of an app — three red spots for one message.
- A badge setting — macOS has one per app, under Notifications.
- Dropping into the window under the tile — no app can be told where; let go of ⌥ and drop there.
