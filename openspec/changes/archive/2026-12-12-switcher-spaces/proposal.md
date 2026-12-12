# Proposal: Windows on other Spaces

## Why
The switcher lists only the current Space. A full-screen window, or anything on another desktop, is missing, which makes the list untrustworthy: the user has to know where a window is before they can switch to it.

## What Changes
- Windows on every Space are listed, including full-screen ones, in the same most-recently-used order.
- A tile for a window on another desktop says which one ("Desktop 2").
- Choosing it switches to that Space and focuses that window. If macOS focuses a different window of the same app, AraUtils corrects it.
- The list is rebuilt when the Space changes, when displays change, and after sleep or unlock.

## Capabilities
### New Capabilities
None.
### Modified Capabilities
- `window-catalog`: which windows are listed, and when the list is re-verified.
- `window-focus`: switching to another Space.
- `switcher-panel`: the desktop label.
- `window-thumbnails`: what windows on other Spaces show.

## Impact
New `SpaceService` in `SwitcherPlatform` behind four more optional private symbols; `AXScanner` and `AXWindowSource`; catalog model; `WindowFocuser`; tile view; fixtures and diagnostics. If the private symbols are missing, the switcher behaves as before and lists the current Space.
