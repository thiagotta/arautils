# Proposal

## Why

Icons and titles are not enough to tell two windows of the same app apart; people recognise windows by how they look. This change adds live window thumbnails and the remaining everyday input (pointer, key repeat, row navigation), which together make the switcher a usable replacement for AltTab's core: the MVP.

## What Changes

- Window thumbnails in each tile, captured with ScreenCaptureKit, cached per window and filled in after the panel is already on screen.
- Tiles take the shape of their window (within limits) when thumbnails are available.
- Screen Recording becomes an optional permission, explained in onboarding; without it the switcher keeps working with icons.
- Pointer input: moving over a tile selects it, clicking switches to it, clicking outside the panel cancels.
- Holding ⇥ or an arrow key repeats at the user's keyboard repeat rate.
- ↑ and ↓ move between rows.

Out of scope (later changes): windows on other Spaces (`switcher-spaces`), window actions (`switcher-actions`), settings (`settings`).

## Capabilities

### New Capabilities
- `window-thumbnails`: what thumbnails show, when they are captured, and how they stay cheap.

### Modified Capabilities
- `permissions`: adds the optional Screen Recording permission.
- `switcher-session`: adds pointer selection and activation, click-outside cancel, key repeat and row navigation.
- `switcher-panel`: adds thumbnails in tiles and window-shaped tiles.

## Impact

- New `ThumbnailService` in `SwitcherPlatform` (ScreenCaptureKit), a `ThumbnailProviding` boundary in `SwitcherCore`, pointer handling in `SwitcherUI`, a key repeater in `AraPlatform`.
- Captures happen only while the switcher panel is visible, so the system's screen-recording indicator appears only then.
