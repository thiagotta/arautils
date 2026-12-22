# Roadmap

Each iteration is one OpenSpec change that goes through the `ux-design` gates and the `qa-review`. Order within "Planned" is the intended order, not a commitment.

## Window switcher

| # | Change | Scope | Status |
|---|---|---|---|
| 1 | `switcher-foundation` | App shell, Accessibility onboarding, live window catalog (current Space, minimised, hidden), MRU order, ⌥⇥ hold-and-release session, glass panel with icon tiles and state badges, focus sequence, snapshot gallery | Done; switching confirmed in use |
| 2 | `switcher-thumbnails` | Window thumbnails (ScreenCaptureKit, cached, filled in after the panel shows), optional Screen Recording permission, real aspect ratios, pointer hover and click, click-outside to dismiss, key repeat, ↑ ↓ between rows | Done (**MVP**) |
| 3 | `switcher-spaces` | Windows on other Spaces and in full screen (WindowServer census), desktop label, cross-Space focus repair, resync on Space change, wake and unlock | Done; switching to another Space seen live, wake and several displays not yet |
| 4 | `switcher-actions` | Close, minimise, full screen, quit and hide from the switcher (W / M / F / Q / H), hover controls, middle-click close | Done; confirmed in use |
| 4a | `switcher-shift-back` | ⇧ steps back on its own while the windows are showing | Done; confirmed in use |
| 5 | `settings` | Settings window with a tab per utility: shortcut recorder, show delay, which windows to list (minimised, hidden apps, other desktops), size, start at login, hide menu bar icon | Done; confirmed in use |
| 6 | `switcher-shortcuts` | Multiple shortcuts with their own filters (only the current screen, only the active app; for example ⌥` for the current app's windows), per-app exceptions, optional ⌘⇥ takeover with safe restore | Done; confirmed in use |
| 6a | `switcher-tile-icon` | Larger app icon over the corner of each picture | Done; confirmed in use |
| 6b | `desktop-badge` | Blue screen with the desktop's number in place of "Desktop 2" | Done; confirmed in use |
| 7 | `switcher-search` | Type to filter with ranked matches and highlighting, browser tabs included (by title and address) | Done; confirmed in use |
| 7a | `settings-sidebar` | Settings with a sidebar and short pages; Dock icon and a place in the switcher while a window of AraUtils is open; the window comes back after a permission | Done; confirmed in use |
| 8 | `switcher-polish` | Dock badges, apps without windows (in the search, optionally in the list), one tile per window with macOS tabs, dragging through the switcher and files onto a tile | Done; confirmed in use (the switcher sometimes stayed on screen after a drag, not explained; logged) |
| 8a | `switcher-extras` | Left over from 8, only if wanted: a large preview of the selected window, opening with a trackpad gesture (needs a private framework and collides with the swipes of macOS) | Open |

## Window layout

Arranging windows with the keyboard, modelled on Windows' Win + arrow keys. See [window-layout.md](window-layout.md).

| # | Change | Scope | Status |
|---|---|---|---|
| 12 | `window-layout` | ⌃⌥ + arrows for halves, quarters and fill, on to the next screen across shared edges, ⇧ to another screen, back to before; in the switcher for the selected window; Window Layout › Keyboard page | Done; seen on real windows, keys by hand and two screens not yet |
| 13 | `window-layout-drag` | Hold ⇧ while dragging a window: a preview of a half, quarter or the whole screen by where the pointer is, on every screen | Done; seen in a live check on one screen, by hand not yet |
| 13a | `window-layout-assist` | After a snap, offer other windows for the other half, through the switcher; only if wanted | Open |

Moving windows to another desktop was considered and dropped: macOS has no public way, and the workarounds take the user along.

## Screenshot tools

In the spirit of Shottr: instant capture, precise selection, quick annotation, nothing in the way. Their steps, from the basics to the advanced ones, are in their own [roadmap](screen-capture-roadmap.md).

| # | Change | Scope | Status |
|---|---|---|---|
| 9 | `capture-area` | Capture an area, a window or the full screen on a frozen screen; copy, save or both; its own page in the settings | Done; seen in use except VoiceOver and two displays |
| 10 | `capture-precision` | Magnifier, selecting and adjusting by keys, Space to move, square and from the centre, capture the previous area | Done; seen in use except VoiceOver and two displays |
| 11 | `capture-thumbnail` | Act on a capture from its picture in the corner: drag it out, copy, save, show in Finder, delete | Done; seen in use except Mail, Messages and VoiceOver |
| 12a | `capture-text` | Copy the text in an area, or what a QR code says, read on the Mac | Done; seen in use except VoiceOver |
| 12b | `capture-pin` | Keep a capture above other windows, where it was taken; move, resize, copy, close | Done |
| 12c | `capture-editor` | Pen, crop, arrow, box, text and solid cover on a capture; undo; copy, save, pin | Done |
| 12d | `capture-annotations` | Highlighter, oval, numbered steps, spotlight, pixelate | Done; seen in a live check, toolbar menus by hand not yet |

## Cross-cutting

- `app-icon`: the macaw as app icon and in the menu bar. Done; confirmed in use.
- `app-icon-layered`: the app icon in layers with its own dark, clear and tinted versions (Icon Composer).
- Releases: notarised builds with a Developer ID, update mechanism.
- Localisation.
- Performance budgets tracked per change in `ux-review.md`.
