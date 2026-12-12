# Proposal: Act on windows from the switcher

## Why
The switcher shows every window, which makes it the natural place to tidy up. Today the user has to switch to a window to close or minimise it, then find the way back.

## What Changes
- While the switcher is open, W closes the selected window, M minimises or restores it, F enters or leaves full screen, H hides or shows its app, and Q quits its app.
- Pointing at a tile shows close, minimise and full-screen buttons. A middle click closes the window.
- After an action, releasing ⌥ closes the switcher without switching, until the selection moves again. The selection ring turns grey to show this.
- State badges follow changes while the switcher is open.
- The setup window names the keys once AraUtils is ready.

Out of scope: choosing other keys (`settings`), capturing all letters (`switcher-search`).

## Capabilities
### New Capabilities
- `window-actions`: what each action does, and when it is refused.
### Modified Capabilities
- `switcher-session`: releasing after an action; badges during a session.
- `switcher-panel`: hover controls and the grey selection.

## Impact
`SwitcherMachine`, `SwitcherCoordinator`, presenter protocol, `SwitcherKeyboard`, a new `WindowOperator` and `KeyboardLayout`, tile and content views, fixtures, setup window.
