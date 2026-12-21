# Proposal: Arrange windows with the keyboard

## Why
Putting a window on half a screen, on the whole screen or on another screen means dragging it and resizing it by hand. macOS' own tiling helps only up to a point: dragging to an edge with another screen behind it slides the window onto that screen instead of tiling it, and its keys (fn⌃ + arrows) do not travel between screens. Windows solved this with one key held and the arrow keys; this change brings that model to AraUtils, using the Accessibility permission it already has.

## What Changes
- A new utility, **Window Layout**. Holding the layout keys (⌃⌥ by default) and pressing an arrow arranges the window in front, as Win + arrow does in Windows:
  - ← → put it on the left or right half; pressing again carries it to the next screen in that direction, across shared edges, wrapping around after the last screen. The opposite arrow puts it back where it was.
  - ↑ fills the screen's usable area; on a half it makes the top quarter.
  - ↓ puts a filled window back where it was, minimises a free one, and on a half makes the bottom quarter.
  - With ⇧, the four arrows move the window to the screen in that direction, keeping its placement or its relative place and size.
- The window keeps the size and place it had before its first arrangement, to go back to.
- While the switcher is open, the same keys (with the hold modifier still down) arrange the selected window, like the existing switcher actions.
- Settings get a Window Layout › Keyboard page: choose the modifiers by pressing them with an arrow, go back to ⌃⌥, or turn the keys off; a legend of what each arrow does. Modifiers that cannot work are refused with the reason, and keys another app holds are pointed out.
- The layout keys exist only while Accessibility is granted, like the switcher's.
- README, a new `docs/window-layout.md`, the roadmap and the architecture page describe the utility.

Out of scope:
- Snapping by dragging a window with a modifier held, with drop zones on every edge including shared ones → `window-layout-drag`.
- Offering other windows to fill the other half after a snap ("snap assist", through the switcher) → `window-layout-assist`, only if wanted.
- Gaps between windows, thirds and other sizes, Stage Manager awareness → later, only if asked.
- Moving windows to another desktop: dropped (no public API, and the workarounds move the user along).

## Capabilities
### New Capabilities
- `window-layout`: placements, what each layout key does to the window in front or the selected window, travel between screens, going back, refusals, and when the keys exist.

### Modified Capabilities
- `settings`: a page for the layout keys; switcher shortcuts that would take the layout keys' modifiers are refused.
- `switcher-session`: ⇧ does not step back while a layout modifier the switcher does not hold is down.

## Impact
- New modules `LayoutCore` (pure: screens, placements, transitions, frames, settings) and `LayoutPlatform` (Accessibility moves and resizes, screens).
- `AraUtils`: a `LayoutFeature` composing hot keys, catalog and switcher; `SettingsStore`, `SettingsWindow` (new utility and page), `ShortcutRecorder` (modifier-only mode), `ShortcutPurpose`, setup copy, snapshot fixtures, live check.
- `SwitcherCore`: a `WindowArranging` boundary and session keys for the layout keys; `SwitcherSettings` problem rules.
- `AraPlatform`: `HotkeyCenter` registering arrow combinations; `SystemShortcuts` checks.
- No new permission, no private symbols.
