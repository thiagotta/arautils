# UX: More shortcuts, ⌘⇥ and exceptions

**Job:** "Get me to the window I mean with the keys my fingers already know."
**Moments that matter:** pressing ⌘⇥ and getting AraUtils; going back and forth within one app; never losing ⌘⇥.

## Settings, Window Switcher tab
Section **Shortcuts**, one row each, same field as before:

| Row | Unset | Set |
|---|---|---|
| All windows | — (always set; ↺ restores ⌥⇥) | "Hold ⌥ and press ⇥. Release ⌥ to switch." |
| Windows of the active app | Field: "Add Shortcut". "For example ⌥`." | "Other apps no longer receive ⌥`." and ✕ to remove |
| Windows on this screen | Field: "Add Shortcut". "The screen you are working on, if you have several." | same |

- ⌘⇥: "Replaces the macOS app switcher while AraUtils is running."
- ⌘`: "Replaces the macOS shortcut for the next window of an app while AraUtils is running."
- Taken twice: "⌥⇥ is already used for all windows."
- Optional shortcut not accepted at launch: orange, "macOS did not give AraUtils this shortcut."

The optional ones start unset. On many keyboards ⌥` types accents, and an update must not take keys away.

Section **Exceptions**, last on the page: one row per app with icon, name, a menu and ✕.
- Menu: "Leave out its windows" (default) · "Turn shortcuts off in it".
- Last row: menu button "Add App…" with the running apps by name, then "Other…". Beside it: "For apps you never switch to, or that need the shortcuts themselves."

## In use
- Same panel, same keys. What is listed shows which shortcut was pressed; no heading.
- Another of the three shortcuts while the panel is open does nothing.
- Active app with one window: that window, already in focus; releasing changes nothing.
- Nothing to list: "No windows to show".
- In an app with shortcuts off, the menu bar menu starts with "Shortcuts are off in Parallels Desktop".

## Budgets
Summon stays within 2 ms; with several screens at most 1 ms more for positions.

## Alternatives
- **A switch "Replace ⌘⇥"** — a second control for what pressing ⌘⇥ in the field already says.
- **⌥` on by default** — handy, but takes a key people type with.
- **Both treatments per app as checkboxes** — nobody needs both at once; one menu reads faster.
