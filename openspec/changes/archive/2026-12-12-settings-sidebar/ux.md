# UX: settings in a sidebar

## Job
Someone changes a setting or allows something, sees that it worked, and leaves.

## Moments that matter
1. Finding the setting: five words in a sidebar instead of one long page.
2. Coming back from System Settings: the window is there, with the new state.
3. Losing sight of the window: Dock, ⌘⇥ and ⌥⇥ all lead back.

## Flow
| State | What the user sees | Leaves by |
|---|---|---|
| No window | Menu bar icon only | Settings…, Permissions…, About, opening AraUtils |
| Window open | Dock icon; AraUtils in ⌘⇥ and ⌥⇥; its own menu bar when active | ⌘W, ✕ → no window |
| Behind other windows | Dock icon | Dock, ⌘⇥, ⌥⇥, opening AraUtils: the window last used comes forward |
| macOS is asking | The question of macOS | Either answer → window in front, row up to date |
| In System Settings, after a button here | System Settings | Allowed → window above it, row up to date. Not allowed → nothing moves |

The window comes back only if it was open, only for what its own button asked, and for ten minutes at most. It does not take the keyboard if macOS does not give it.

## Surface
- One window, 680 × 480 pt, not resizable. Sidebar 180 pt, page 500 pt. The window never changes size, so the sidebar never moves.
- Sidebar (system sidebar style): General; heading "Window Switcher": Shortcuts, Windows, Search, Exceptions. Always visible. A later utility adds its heading and pages.
- Title bar: page name, with the utility below it.
- Pages are grouped forms. A page scrolls only if it has more than fits: many browsers or exceptions.

| Page | Holds |
|---|---|
| General | Start at login, menu bar icon · Permissions… · Quit AraUtils |
| Shortcuts | The three shortcuts |
| Windows | Windows to Show · Appearance (size, delay) |
| Search | Find browser tabs, browsers |
| Exceptions | Apps treated differently |

"Window switching is off" stands at the top of each page of the switcher. A shortcut that may not work opens Shortcuts, unless the window is open already.

## Input
↑ ↓ in the sidebar choose the page, ⇥ goes into the page, ⌘W closes, ⌘, opens the settings from any window of AraUtils. In ⌥⇥: W closes the window, H hides and Q quits AraUtils; M and F beep, as the window can do neither.

## Motion
None of our own.

## Copy
| Where | Text |
|---|---|
| General, Permissions | Permissions · "Accessibility and Screen Recording." · Show… |
| General, Quit | "AraUtils keeps running when you close this window." · Quit AraUtils |
| Switching off | Accessibility is not allowed. · Permissions… |
| General, Accessibility missing | Accessibility is not allowed, so window switching is off. |
| Name in ⌥⇥ | Settings |

## Alternatives considered
- Toolbar tabs for Shortcuts, Windows, Search… — the screenshot tools would need the same names again.
- Tabs inside the Window Switcher tab — two rows of tabs, and the window would jump in height.
- A Dock icon all the time — a utility that is used by shortcut should not take a place there.
- Floating the settings window above everything — it would cover what macOS asks.
