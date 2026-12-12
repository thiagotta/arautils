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

- **Every window, most recent first**, with minimised and hidden ones and those on other desktops.
- **Pictures, not guesses.** See each window before you switch to it.
- **Tidy up on the way.** Close, minimise, hide or quit from the keyboard or with the pointer.
- **Yours to adjust.** Pick the shortcuts, the size and which windows appear.

[All keys and options →](docs/window-switcher.md)

<div align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/settings-dark.png">
  <img src="docs/images/settings-light.png" width="420" alt="Switcher settings: shortcuts, windows to show, appearance and exceptions">
</picture>
</div>

## Coming next

**Screenshot tools**: capture, annotate and pin, in the spirit of Shottr. See the [roadmap](docs/roadmap.md).

## Get it

AraUtils is in early development and has no ready-made download yet. Building it takes macOS 26 on Apple Silicon and the Xcode Command Line Tools:

```bash
git clone https://github.com/thiagotta/arautils.git
cd arautils
scripts/make-signing-identity.sh   # once, so permissions survive rebuilds
scripts/run.sh                     # build, sign and launch
```

On first launch it asks for the **Accessibility** permission, which it needs to see and focus windows. **Screen Recording** is optional and adds the window pictures.

Want to work on it? Start with [docs/development.md](docs/development.md).

## Acknowledgements

The switcher's behaviour is modelled on [AltTab](https://github.com/lwouis/alt-tab-macos) (GPL-3.0). AraUtils shares no code with it; its source was studied to learn how macOS behaves. The technique for making a specific window key comes from [yabai](https://github.com/koekeishiya/yabai) (MIT).

## Licence

[MIT](LICENSE)
