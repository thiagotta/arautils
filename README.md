<div align="center">

<img src="docs/images/icon.png" width="160" alt="AraUtils icon: a hyacinth macaw with a yellow gear for an eye">

# AraUtils

**Small, fast, native utilities for macOS, in one menu-bar app.**

![macOS 26](https://img.shields.io/badge/macOS-26-2f4bc0)
![Apple Silicon](https://img.shields.io/badge/Apple_Silicon-native-2f4bc0)
![Swift 6](https://img.shields.io/badge/Swift-6-f9c94e)
[![MIT licence](https://img.shields.io/badge/licence-MIT-f9c94e)](LICENSE)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/switcher-dark.png">
  <img src="docs/images/switcher-light.png" alt="The window switcher: a row of window pictures with app icons, one of them selected">
</picture>

</div>

## Window switcher

Hold ⌥, press ⇥, let go: you are in the window you wanted. Not just the app, the exact window.

- **Every window, most recent first**: minimised, hidden or on another desktop, with its app's badge from the Dock.
- **Pictures, not guesses.** See each window before you switch to it.
- **Type to find it.** Windows and apps by name, and browser tabs by title or address.
- **Tidy up on the way.** Close, minimise, hide or quit without switching, or take a file along to another window.
- **Yours to adjust.** Pick the shortcuts, the size and which windows appear.

[All keys and options →](docs/window-switcher.md)

<div align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/settings-dark.png">
  <img src="docs/images/settings-light.png" width="560" alt="The settings: a sidebar, and the page for which windows to show and how">
</picture>
</div>

## Window layout

Hold ⌃⌥ and press an arrow: the window in front takes half the screen, a quarter or all of it. Press again to carry it on to the next screen.

- **Like Win + arrow keys.** ← → for halves, ↑ to fill, ↓ to go back. Halves become quarters with ↑ and ↓.
- **Across screens.** Over shared edges too, where dragging slides onto the next screen. Add ⇧ to send a window straight to the screen in that direction.
- **Back to before** with the opposite arrow.
- **From the switcher**, for the selected window.
- **Or drag it.** Hold ⇧ while dragging a window: a corner, a side or the top of any screen shows where it will land.

[All keys and options →](docs/window-layout.md)

<div align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/layout-dark.png">
  <img src="docs/images/layout-light.png" width="560" alt="The Window Layout settings: the keys ⌃⌥ Arrows and what each arrow does">
</picture>
</div>

## Screenshots

Press ⇧⌘2, drag over what you want to show, paste it. The screen stands still while you choose.

- **An area, a window or the whole screen.** Space switches to windows, ⇧⌘1 takes the screen.
- **To the pixel.** A magnifier while you aim, arrow keys to nudge, and the last area again with one shortcut.
- **Sharp at its size.** Pasted at the size you saw it.
- **Mark it up.** Click the picture to circle, highlight, number steps, spotlight, crop, and cover what nobody should see.
- **Text too.** ⌃⇧⌘2 copies the text in an area, or what a QR code says, read on your Mac.
- **Copied, saved or both**, without the app you were in losing its place. Then drag it from the corner into any app, pin it above your windows, or save, show or delete it there.

[All keys and options →](docs/screen-capture.md)

<div align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/capture-dark.png">
  <img src="docs/images/capture-light.png" width="560" alt="Choosing an area: the screen dimmed, the chosen part bright with a white edge and its size below it">
</picture>
</div>

## Coming next

Measuring on the frozen screen, scrolling captures and capture history. See the [roadmap](docs/roadmap.md) and the [screenshot roadmap](docs/screen-capture-roadmap.md).

## Get it

AraUtils is in early development and has no ready-made download yet. Building it takes macOS 26 on Apple Silicon and the Xcode Command Line Tools:

```bash
git clone https://github.com/thiagotta/arautils.git
cd arautils
scripts/make-signing-identity.sh   # once, so permissions survive rebuilds
scripts/run.sh                     # build, sign and launch
```

On first launch it asks for the **Accessibility** permission, which it needs to see and focus windows. **Screen Recording** is needed for screenshots and adds the window pictures; window switching works without it.

Want to work on it? Start with [docs/development.md](docs/development.md).

## Acknowledgements

The technique for making a specific window key comes from [yabai](https://github.com/koekeishiya/yabai) (MIT).

## Licence

[MIT](LICENSE)
