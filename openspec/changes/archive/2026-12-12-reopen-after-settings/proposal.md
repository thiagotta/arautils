# Proposal: Reopen after System Settings quits the app

## Why
After Screen Recording is switched on, System Settings offers "Quit & Reopen". It quit AraUtils but did not open it again, so the user was left without the app and no sign of why. The system log shows no attempt to launch it. A restart was also silent: with both permissions allowed no window appeared, so it looked as if nothing had happened.

## What Changes
- When System Settings asks AraUtils to quit, AraUtils opens itself again.
- After that, and after its own Restart button, the setup window appears and shows the result.

## Capabilities
### New Capabilities
None.
### Modified Capabilities
- `permissions`

## Impact
`AppDelegate`, `LaunchIdentity`.
