# Proposal: Ask for permissions as arautils, however it is started

## Why
macOS gives permission prompts and grants to the app *responsible* for a process. Started directly from a shell, arautils counts as part of the app that owns the shell, so the prompt named Claude instead of arautils, and allowing it would have given the permission to the wrong app.

## What Changes
- At start, arautils checks whether it is responsible for itself. If not, it starts itself again through Launch Services and exits before asking for anything.
- `scripts/diagnose.sh` runs diagnostics the same way, so it reports arautils' own permissions.

## Capabilities
### New Capabilities
None.
### Modified Capabilities
- `permissions`: prompts always name arautils.

## Impact
`AraPlatform` (`LaunchIdentity`, one more optional private symbol), `main.swift`, diagnostics. No visible surface changes, so the UX gates do not apply.
