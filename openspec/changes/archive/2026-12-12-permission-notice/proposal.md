# Proposal: Never be silently off

## Why
Without Accessibility the switcher does nothing, yet the app can look as if it simply started: the setup window is an ordinary window that can open behind others or be buried, opening the app again does nothing, and the menu bar icon looks the same whether the switcher works or not.

## What Changes
- At launch without Accessibility, the setup window opens in front, on the current Space, and its heading says window switching is off.
- Opening AraUtils while it is already running shows the setup window.
- The first click for Screen Recording leaves the system prompt uncovered. Opening System Settings over it hid the prompt, and AraUtils never reached the list.
- If Accessibility still does not apply after a visit to System Settings, the row says how to replace a stale entry.
- The product name is written AraUtils everywhere a person reads it. Bundle id, repository and certificate names stay as they are.
- The menu bar icon is crossed out while the switcher is off.

## Capabilities
### New Capabilities
None.
### Modified Capabilities
- `permissions`: how a missing permission is announced.
- `app-shell`: the icon shows whether the switcher is on; opening the app again responds.

## Impact
`AraUtils` only: app delegate, onboarding window, menu bar controller, snapshots.
