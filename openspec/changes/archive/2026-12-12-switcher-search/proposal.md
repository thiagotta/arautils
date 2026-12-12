# Search windows and browser tabs

## Why
With many windows, finding one by its picture is slow, and long titles are cut off. And what people look for is often not a window but a browser tab, which no switcher tile shows.

## What changes
- **S** in the open switcher, or "Search Windows…" in the menu bar menu, starts a search. ⌥ can be let go, and typing filters the windows with the best match selected.
- Matching tabs of Safari, Chrome, Brave and other Chromium browsers are listed below the windows, found by title or address. Return goes to the tab.
- A setting for browser tabs, with the state of each browser. macOS asks once per browser, and only when the user clicks Allow.

## Impact
New capability `switcher-search`; `switcher-session`, `switcher-panel`, `settings`, `app-shell`. While searching, the panel takes the keyboard (not before). New permission: Automation, per browser, optional.

## Not included
Firefox, which offers its tabs to no other app; closing tabs from the list; a shortcut that opens the search directly.
