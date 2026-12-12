# Design

**1. `SwitcherSettings` is a pure value** with defaults and its own reading and writing of plain property-list values. Anything missing or invalid becomes the default, so a damaged preference cannot leave the switcher unusable. `SettingsStore` keeps it in `UserDefaults` and publishes changes.

**Categories.** `SettingsCategory` lists the tabs; a utility adds one case and one page. Stored values are named by owner (`app.…`, `switcher.…`).

**2. Filtering happens when a session opens,** in the coordinator. The catalog stays complete, so order and focus history survive a change of settings, and a window minimised during a session keeps its tile. A minimised window is judged only by the "minimised" setting: it comes back on the current desktop.

**3. Any shortcut.** The modifiers are what is held; the key is what is tapped. `ShortcutRules` refuses what cannot work. macOS' own shortcuts come from `CopySymbolicHotKeys`, which lists ⌘⇥ too. Registration by another app cannot be detected, only refusals by macOS.

**4. Recording** uses a local event monitor and releases the trigger meanwhile. One object owns that state, and every way out (Escape, focus loss, window closing, success) goes through the same `stop`, so the switcher cannot stay off.

**5. Login** uses `SMAppService.mainApp`. Its status is the truth and is read again when the window becomes active.

**6. Starting with a hidden icon.** The open event says whether macOS started the app at login; only then does it start without a window.

**7. Main menu.** An app without a Dock icon shows no menu bar, but ⌘W and ⌘Q work only through a main menu, so one is installed.

## Risks
- With ⌃ as the held key, ⌃→ and ⌃← may go to Mission Control instead of the switcher. ⇥ and ⇧ still work, and the window says so.
- Several apps can register the same shortcut, and macOS does not tell. AraUtils cannot warn about that.
- The login item points at the app where it is. Moving the app means switching it on again.
