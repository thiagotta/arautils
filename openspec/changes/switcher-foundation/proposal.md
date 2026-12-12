# Proposal

## Why

arautils needs its first utility: a window switcher that, unlike the system ⌘⇥, switches between individual windows in most-recently-used order. This change lays the foundation for the whole app (shell, permissions, build, architecture) and delivers a usable keyboard-driven switcher without thumbnails, which follow in the next change.

## What Changes

- New menu-bar app shell with no Dock icon, built with Swift Package Manager and signed locally.
- Accessibility permission onboarding that explains the need, opens the right System Settings pane and continues without a restart once granted.
- A live catalog of user-facing windows of regular apps on the current Space, including minimised windows and windows of hidden apps, kept in most-recently-used order.
- A hold-and-release keyboard session: ⌥⇥ / ⌥⇧⇥ to cycle, arrows to move, release ⌥ to switch, Escape to cancel; a quick tap switches to the previous window without showing any UI.
- A Liquid Glass HUD panel that lists windows as tiles (app icon, title, state badges), never takes keyboard focus and never activates arautils.
- Reliable focusing of the chosen window, including restoring minimised windows and windows of hidden apps.
- A snapshot mode that renders the panel from fixtures for design review.

Out of scope (later changes): window thumbnails, pointer interaction, key repeat, windows on other Spaces, window actions (close/minimise/quit), settings UI, customisable shortcuts, login item.

## Capabilities

### New Capabilities
- `app-shell`: how arautils is present on the system (menu bar item, menu, lifecycle).
- `permissions`: which system permissions arautils needs, how it asks, and how it behaves with and without them.
- `window-catalog`: which windows the switcher knows about, their state, and their order.
- `switcher-session`: the keyboard interaction for summoning, navigating, committing and cancelling a switch.
- `switcher-panel`: what the switcher shows on screen and where.
- `window-focus`: what happens to the chosen window when a switch is committed.

### Modified Capabilities

None.

## Impact

- New Swift package with modules `AraCore`, `AraDesign`, `AraPlatform`, `SwitcherCore`, `SwitcherPlatform`, `SwitcherUI` and the `AraUtils` executable (see `docs/architecture.md`).
- Uses private macOS symbols (SkyLight and HIServices) for window identity and focusing, resolved at run time; the app is therefore not sandboxed and not App Store eligible.
- Requires the Accessibility permission. Registers the global shortcuts ⌥⇥ and ⌥⇧⇥, which apps can no longer receive while arautils runs.
- Build scripts under `scripts/`; no third-party dependencies.
