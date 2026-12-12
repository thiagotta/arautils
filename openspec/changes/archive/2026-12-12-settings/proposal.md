# Proposal: Settings

## Why
Everything is fixed today: the shortcut, what is listed, how large it is. People who use ⌥⇥ for something else, or never want to see minimised windows, have no way out.

## What Changes
- A settings window, opened from the menu bar or by opening AraUtils again, with one tab for AraUtils itself and one per utility.
- Choose the shortcut by pressing it.
- Choose whether minimised windows, windows of hidden apps and windows on other desktops are listed.
- Choose the size of the windows in the switcher and how long ⌥ is held before they appear.
- Start at login.
- Hide the menu bar icon.

Out of scope: "only this screen" and "only the active app" (`switcher-shortcuts`, where each shortcut gets its own filter), taking over ⌘⇥ (`switcher-shortcuts`), choosing the keys used inside the switcher.

## Capabilities
### New Capabilities
- `settings`: the window, each setting and its effect.
### Modified Capabilities
- `app-shell`: menu, icon, opening a running copy.
- `switcher-panel`: wording of the empty state.
- `permissions`: the setup window names the chosen shortcut and offers another.

## Impact
New `SwitcherSettings`, `WindowFilter`, `ShortcutRules` (pure), `SettingsStore`, `SettingsWindow`, `ShortcutRecorder`, `LoginItem`, `SystemShortcuts`. `SwitcherKeyboard` takes any shortcut.
