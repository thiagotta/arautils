# Roadmap

Each iteration is one OpenSpec change that goes through the `ux-design` gates and the `qa-review`. Order within "Planned" is the intended order, not a commitment.

## Window switcher

| # | Change | Scope | Status |
|---|---|---|---|
| 1 | `switcher-foundation` | App shell, Accessibility onboarding, live window catalog (current Space, minimised, hidden), MRU order, ⌥⇥ hold-and-release session, glass panel with icon tiles and state badges, focus sequence, snapshot gallery | Done; switching confirmed in use |
| 2 | `switcher-thumbnails` | Window thumbnails (ScreenCaptureKit, cached, filled in after the panel shows), optional Screen Recording permission, real aspect ratios, pointer hover and click, click-outside to dismiss, key repeat, ↑ ↓ between rows | Done (**MVP**) |
| 3 | `switcher-spaces` | Windows on other Spaces and in full screen (WindowServer census), desktop label, cross-Space focus repair, resync on Space change, wake and unlock | Done; switching to another Space seen live, wake and several displays not yet |
| 4 | `switcher-actions` | Close, minimise, full screen, quit and hide from the switcher (W / M / F / Q / H), hover controls, middle-click close | Built; live checks pending |
| 4a | `switcher-shift-back` | ⇧ steps back on its own while the windows are showing | Built; live checks pending |
| 5 | `settings` | Settings window: shortcut recorder, show delay, which windows to list (minimised, hidden, current Space, current screen, active app only), tile size, start at login, hide menu bar icon | Planned |
| 6 | `switcher-shortcuts` | Multiple shortcuts with their own filters (for example ⌥` for the current app's windows), per-app exceptions, optional ⌘⇥ takeover with safe restore | Planned |
| 7 | `switcher-search` | Type to filter with ranked matches and highlighting | Planned |
| 8 | `switcher-polish` | Windowless apps, tab groups, Dock badges, drag a file onto a tile, selected-window preview, trackpad gesture trigger | Planned |

## Screenshot tools

Modelled on what makes Shottr pleasant: instant capture, precise selection, quick annotation, nothing in the way.

| # | Change | Scope |
|---|---|---|
| 9 | `capture-area` | Global shortcut, crosshair area selection with magnifier and pixel dimensions, window and full-screen capture, copy to clipboard and save |
| 10 | `capture-editor` | Lightweight editor: arrows, boxes, text, blur/pixelate, crop, colour picker |
| 11 | `capture-extras` | Scrolling capture, pin a capture on screen, text recognition, measure distances, history |

Shared pieces already in place for these: `HotkeyCenter`, `Permissions`, design tokens, the HUD panel, the snapshot gallery, and the ScreenCaptureKit service from iteration 2.

## Cross-cutting

- Releases: notarised builds with a Developer ID, update mechanism.
- Localisation.
- Performance budgets tracked per change in `ux-review.md`.
