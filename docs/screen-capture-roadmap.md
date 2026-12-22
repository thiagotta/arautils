# Screen capture roadmap

The plan for AraUtils' second utility, in the spirit of Shottr: instant, precise, nothing in the way. It refines the "Screenshot tools" part of [roadmap.md](roadmap.md); the window switcher is planned there. The background is in [research/screen-capture-on-macos.md](research/screen-capture-on-macos.md).

Each step is one OpenSpec change with the usual `ux-design` gates and `qa-review`, and is useful without the ones after it.

## Steps

| # | Change | What you can do afterwards | Size | Status |
|---|---|---|---|---|
| **Basics** | | | | |
| S1 | `capture-area` | Press a shortcut, drag over an area or click a window, and paste it. Or capture the full screen. Copy, save, or both | L | Done; seen in use except VoiceOver and two displays |
| S2 | `capture-thumbnail` | Act on the capture from the small picture in the corner: drag it into an app, save, copy, show in Finder, delete | M | Done; seen in use except Mail, Messages and VoiceOver |
| S3 | `capture-precision` | Hit the exact pixel: magnifier, adjust the selection with the pointer and keys, move it with Space, square, draw it by keyboard, repeat the last area | M | Done; seen in use except VoiceOver and two displays |
| **Everyday** | | | | |
| S4 | `capture-text` | Select an area and paste its text, or what a QR code says | S | Done; seen in use except VoiceOver |
| S5 | `capture-editor` | Pen, crop, arrow, box, text, solid cover; undo, copy, save | XL | Done |
| S6 | `capture-pin` | Keep a capture floating above other windows | S | Done |
| **Advanced** | | | | |
| S7 | `capture-annotations` | Highlighter, step counter, spotlight, ovals, pixelate | L | Done |
| S8 | `capture-measure` | Distances between edges, the colour under the pointer, contrast | M | |
| S9 | `capture-scrolling` | One long picture of a page; you scroll at first, automatic later | XL | |
| S10 | `capture-shortcuts` | Use ⌘⇧3 and ⌘⇧4 with safe restore, capture after a delay, `arautils://` addresses for Raycast and Shortcuts | M | |
| S11 | `capture-history` | Find recent captures again | M | |

**First usable version: S1.** It replaces ⌃⌘⇧4. **Everyday replacement for Shottr's basics: S1 to S5.**

### Why this order

- S1 freezes the screen although a live overlay would be simpler. S3, S4 and S8 all need the frozen picture, and changing to it later would mean building the overlay twice.
- S2 and S3 improve every single capture, so they come before anything that only some captures need.
- S4 comes before the editor because it is small: Vision does the work and the selection exists already.
- S5 is the biggest step. It starts with six tools on purpose (the pen joined after use showed most marks are circles and underlines); S7 adds the others once the canvas has proven itself.
- S9 is the least certain. It comes late so that its difficulties hold nothing up.
- S10 can move forward if ⌘⇧2 turns out to be a nuisance. Until then, Apple's shortcuts can be switched off by hand in System Settings.

### Not planned

Uploads and accounts, video, hand-drawn style, backdrops and before/after pictures. The reasons are in the research.

## Rules for all steps

1. **Instant.** Every step keeps the time from shortcut to usable overlay. S1 measures it; later steps may not make it worse.
2. **What you saw is what you get.** Captures are cut from the frozen picture, down to the pixel.
3. **Nothing leaves the Mac.** Text recognition runs locally. Captures are written nowhere but where the user chose; nothing is kept in secret. S11 therefore has to ask before it keeps anything.
4. **Hiding means gone.** Covered content is not in the exported file. Solid cover is the default, because pixelated text can be reconstructed.
5. **No new permission without need.** Screen Recording is enough up to S8. Automatic scrolling in S9 needs Accessibility, which AraUtils has for the switcher.
6. **Independent of the switcher.** Capturing works while window switching is off, and the other way round.

## Structure

A trio like the switcher's, per the rule in [architecture.md](architecture.md):

| Module | Contents from S1 | Later |
|---|---|---|
| `CaptureCore` | Session machine, selection geometry, settings, file names, boundaries | Edges (S8), stitching (S9), annotations as values (S5) |
| `CapturePlatform` | ScreenCaptureKit, window list, clipboard, files | Vision (S4), streams (S9) |
| `CaptureUI` | Overlay, confirmation, fixtures | Thumbnail (S2), magnifier (S3), editor (S5), pin (S6) |

Shared and used as it is: `HotkeyCenter`, `Permissions`, `AraDesign`, `AppWindows`. To be made usable by both: the shortcut recorder, which today knows only the switcher's shortcuts.

## Working next to the window switcher

Both utilities are developed in parallel sessions.

| | Files |
|---|---|
| Only for capturing | `docs/screen-capture-roadmap.md`, `docs/research/screen-capture-on-macos.md`, later `docs/screen-capture.md`; `openspec/changes/capture-*`; `Sources/Capture*`, `Tests/Capture*` |
| Only for the switcher | `docs/window-switcher.md`, `docs/research/window-switching-on-macos.md`, `openspec/changes/switcher-*`, `Sources/Switcher*`, `Tests/Switcher*` |
| Shared | `Package.swift`, `README.md`, `docs/roadmap.md`, `docs/architecture.md`, `docs/design/design-system.md`, `Sources/Ara*`, `openspec/specs/` |

- Plan in parallel, build one after the other: start S1 when `switcher-polish` is finished. Its first task times real captures and decides how the overlay works, and that needs AraUtils' permissions.
- Those belong to the build in the main checkout. One from a worktree has another path, and macOS may ask for everything again. Two sessions building in the main checkout would replace each other's app.
- Archive one change at a time: both write to `openspec/specs/settings/spec.md`.
- `docs/roadmap.md` still has three coarse rows for the screenshot tools. Replace them with a link here once the switcher session is done with that file.
