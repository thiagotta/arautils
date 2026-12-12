# Proposal: Macaw icons for the app and the menu bar

## Why
The app icon is a stand-in, two windows on blue, and the menu bar shows a stock symbol that many apps use. Neither says "AraUtils". The user chose a macaw (arara) whose eye is a gear; the drawings are in `Resources/IconArt.af`.

## What Changes
- The app icon is the blue macaw with the yellow gear eye, everywhere macOS shows it: Finder, Spotlight, System Settings, the setup window and About.
- At small sizes the icon fills its shape. Today macOS puts the 16 and 32 px icon on a grey plate, which makes it a third smaller.
- The menu bar item is the macaw's head in one colour, crossed out while the switcher is off. Tooltip, VoiceOver text and menu stay as they are.

Out of scope: a layered icon with its own dark, clear and tinted versions, made with Icon Composer (`app-icon-layered`, with the release work in the roadmap). Until then macOS derives those from the flat icon. The Window Switcher tab in settings keeps `rectangle.on.rectangle`: it stands for that utility, not for AraUtils.

## Capabilities

### New Capabilities
None.

### Modified Capabilities
- `app-shell`: what the menu bar icon shows; new requirement for the app icon.

## Impact
`IconArt.af` gets an artboard per icon, exported as PDFs into `Resources/`. `MenuBarIcon` in `AraUtils`, `scripts/make-app-icon.swift`, `scripts/build-app.sh`, `Resources/AppIcon.icns`, the snapshot gallery and `docs/design/design-system.md`. No new dependencies, permissions or settings. Building the app still needs only the Command Line Tools, and not Affinity.
