# Window switcher polish

## Why
Four things people know from the Dock and ⌘⇥ are missing from the switcher: the red badge that says where something is waiting, apps that run without a window, dragging a file to another window on the way, and the certainty that a window with tabs is one window.

## What changes
- The badge an app has in the Dock is shown on its icon in the switcher.
- Apps without open windows are found by a search. A setting lists them at the end of the switcher, too; it is off at first.
- While dragging something, the switcher can be opened and a window pointed at: let go of ⌥ and the window comes forward with the drag going on. A file dropped on a tile opens in that app.
- A window with macOS tabs is one tile, checked for real.

## Impact
`window-catalog`, `switcher-panel`, `switcher-session`, `switcher-search`, `settings`, `window-actions`. No new permission: the Dock is read through Accessibility.

## Not included
- A large preview of the selected window: it would flash big pictures on the hot path.
- Opening the switcher with a trackpad gesture: needs a private framework and collides with the swipes of macOS.
- Finding the tabs of apps other than browsers.
