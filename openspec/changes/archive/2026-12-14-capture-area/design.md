# Design

## Context

See `docs/research/screen-capture-on-macos.md` for the macOS side and `docs/screen-capture-roadmap.md` for what builds on this. What the user sees and presses is fixed in `ux.md`. Already there: Carbon hot keys (`HotkeyCenter`), the Screen Recording flow (`Permissions`), a non-activating panel that takes the keyboard (the switcher's search), and settings pages grouped by utility. The shortcut recorder and its rules know only `SwitcherScope`.

## Goals / Non-Goals

**Goals:**
- A frozen picture that later steps (magnifier, text, measuring) can read.
- Everything that decides something is pure and tested: session, geometry, names, where a capture goes.
- The two utilities do not know each other.

**Non-Goals:**
- A common base for the switcher's and the capture overlay's panels. Two users are too few to know what it should be.
- Replacing `ThumbnailService`. It has other needs: small, cached, many.

## Decisions

**1. A trio of modules.** `CaptureCore` (pure), `CapturePlatform`, `CaptureUI`, composed by a `CaptureFeature` in the executable, as `SwitcherFeature` does. *Alternative:* extending the switcher's modules, which would tie two utilities together that share nothing but the app.

**2. A clear overlay, then the picture.** The trigger puts up the panels of decision 6, clear and without taking the keyboard, so that clicks are ours from the first moment. At the same time it starts one `SCScreenshotManager.captureScreenshot(rect:configuration:)` per display, concurrently and off the main thread; the pictures appear together when all are there, and only then does a panel take the keyboard. SDR, `showsCursor = false` (it is on by default). The call needs no list of shareable content, which the filter-based one does. The panels may be in the picture, but as they are clear they leave no trace in it; task 1.2 checks that. Clear windows let clicks through unless `ignoresMouseEvents` is set to false explicitly. *Alternative:* panels only once the picture is there. Simpler, but a drag begun in the first 100 ms would move or select something in the app below.

*Fallback* if 150 ms cannot be met: the selection can be drawn over the live screen until the picture arrives. The wait is then not felt, and what is captured is still the moment of the shortcut, or shortly after.

*Measured* (task 1.2, 2026-12-14, built-in display of 1470 × 956 points at 2×, debug build, `scripts/live-check.sh capture`): ten runs took 60, 26, 31, 28, 32, 30, 28, 53, 37 and 43 ms, median 32. The picture has 2940 × 1912 pixels, the display's own. Clear panels left the pixels below them unchanged, and a menu open in another app stayed open. The fallback is not needed. Not measured: more than one display, as only one was connected.

*Found in the live check* (same day): a nonactivating panel that becomes key makes AppKit report AraUtils as active, but macOS sends no activation, the menu bar stays with the app in front and the keyboard goes back to it; the check judges by what macOS says. The pointer of an app that is not active is ignored by macOS unless the private connection property `SetsCursorInBackground` is set (`PrivateSymbols.allowPointerInBackground`, optional), and even then the crosshair takes effect only once the panel has the keyboard, about 50 ms after the shortcut. Until then the pointer is the one it was.

A picture that never comes would leave clear panels taking every click, without the keyboard for Escape. After 3 s without an answer the capture therefore counts as failed.

If one display fails, the capture fails as a whole. A display that stays live among frozen ones would look like a bug.

**3. A pure session machine.** `CaptureMachine` has the states of `ux.md` (`idle`, `freezing`, `choosingArea`, `dragging`, `choosingWindow`, `delivering`) and turns inputs (a `pointerDown` while still freezing starts the drag as soon as the picture is there; `trigger`, `frozen`, `pointerDown/Moved/Up`, `space`, `back`, `interrupted`, `failed`) into effects (`freeze`, `showOverlay`, `hideOverlay`, `updateSelection`, `highlight`, `deliver`, `report`). A session number discards pictures that arrive after the session ended.

**4. One place for coordinates.** The core counts in points from the top left of the first display, as ScreenCaptureKit and the window list do. `DisplaySnapshot` has a display's frame and scale; `SelectionGeometry` clamps a selection to its display, rounds it outwards to whole pixels and gives the pixel rectangle for cropping. Only `CaptureUI` knows AppKit's upside-down coordinates.

**5. Windows.** `CGWindowListCopyWindowInfo` (on screen, no desktop elements) is read off the main thread together with the freeze. The core keeps ordinary windows (level 0) that are visible and not tiny, front to back, and finds the one under the pointer. A failed list is "unknown": Space then does nothing and the log says why. On a click, that window alone is captured again with a `desktopIndependentWindow` filter and `ignoreShadows`; if this fails, its frame is cut from the frozen picture.

This second capture is the one exception to "what you saw is what you get": a window whose content changed meanwhile shows the newer content. It is the price for covered windows being complete.

**6. Overlay.** One borderless non-activating `NSPanel` per display at the shielding level, joining all Spaces and full screen. The one under the pointer is the key window; clicks on others work regardless. The picture is the contents of a layer, and dimming and edges are shape layers above it, so that a drag changes paths and draws no picture. Losing the key status, a change of displays or Space, sleep and lock all send `interrupted`.

**7. Delivery.** `CaptureDestination` (copy, save, both) is decided in the core, as is the plan when saving fails. An actor crops, encodes the PNG with its resolution and writes the file, created exclusively so that nothing is replaced. The clipboard gets the finished PNG data, and the confirmation follows. `ClipboardWriting` and `CaptureStoring` are boundaries with fakes. *Alternative:* promising the data to the clipboard and encoding on paste. Quicker, but the capture is lost if AraUtils quits, and "Copied" would not be quite true.

**8. Shortcuts.** `ShortcutRecorder` is made independent of `SwitcherScope`: it records for an identifier, and its owner supplies the rules, the other shortcuts in use and the action. `CaptureShortcutRules` is pure and lives in `CaptureCore`; the switcher's rules stay as they are, apart from asking about all shortcuts of AraUtils. While either utility records, both let go of their shortcuts. `HotkeyCenter.unregisterAll` must not be used by one utility, as it would take the other's. Capture shortcuts are registered without Accessibility; Carbon does not need it.

**9. Settings.** A pure `CaptureSettings`, read and stored by `SettingsStore` under `capture.` like `SwitcherSettings`. Damaged values count as the default. The folder is stored as a path; a bookmark would survive renaming, but the app is not sandboxed and a missing folder is reported anyway.

**Informed by others:** freezing the screen and the thumbnail in the corner are known from Shottr and macOS; Space for windows from macOS. Taken from their documentation, no code.

## Risks / Trade-offs

- [Freezing takes longer than 150 ms, above all with several displays] → measured first, in task 1.2, before anything is built on it; fallback in decision 2.
- [An open menu may keep the shortcut from arriving, or close] → tried in 1.2 and written down. Not promised in the specs.
- [Another screenshot app, such as Shottr, uses ⌘⇧2 as well] → both may then react, and macOS does not tell us. The shortcut can be changed; QA tries it.
- [Each picture takes memory: 17 MB for the built-in display, 59 MB for a 5K one] → released when the session ends.
- [macOS asks again about Screen Recording from time to time, possibly in the middle of a capture] → a capture that fails is reported, never treated as an empty picture.
- [Dismissing the confirmation and capturing at once may still catch it] → the capture starts after the window is off the screen; checked live.
- [Saving to the Desktop may make macOS ask once] → the default folder avoids it; checked live.
- [`switcher-polish` is being built at the same time] → the modules are new; shared files are changed in groups 4 and 5, after it is done.
