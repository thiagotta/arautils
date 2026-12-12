# Settings in a sidebar, and windows that do not get lost

## Why
Seen in use:
- The Window Switcher tab has grown to five sections and has to be scrolled on a laptop display.
- AraUtils has no Dock icon, is not in ⌘⇥, and leaves its own windows out of ⌥⇥. When System Settings comes forward to allow something, the settings window is behind it with no way back but the menu bar.

## What changes
- A sidebar with General, then the pages of each utility under its name. For the window switcher: Shortcuts, Windows, Search, Exceptions. Each fits without scrolling; the window keeps its size.
- While a window of AraUtils is open, AraUtils is in the Dock, in ⌘⇥ and, with that window, in its own switcher. With the last window closed it is a menu bar app again.
- After something was allowed, the window it was allowed from comes back to the front by itself.

## Impact
`settings`, `app-shell`, `window-catalog`. No setting is added, removed or renamed.

## Not included
Minimising the settings window; resizing it; a search field in the settings.
