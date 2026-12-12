# Tasks

## 1. The artwork
- [x] 1.1 One artboard per icon in `IconArt.af`, with the menu bar icons as single shapes and thicker lines. Verify with a picture from Affinity
- [x] 1.2 `AppIcon.pdf`, `MenuBarIcon.pdf` and `MenuBarIconOff.pdf` in `Resources/`. Verify that they look like the artboards

## 2. Menu bar
- [x] 2.1 `MenuBarIcon` loads the macaw as an 18 × 18 pt template image with the existing descriptions, and `build-app.sh` copies the files. Verify with tests: template, size, description, gear open and eye filled, and that the head does not move when crossed out
- [x] 2.2 Snapshots `menubar-off-on-light` and `-dark` show the new icons, with a second row enlarged to judge the gaps. Verify with `scripts/ux-snapshots.sh`
- [x] 2.3 Update "Menu bar item" in `docs/design/design-system.md`. Verify that `rectangle.on.rectangle` is left only for the Window Switcher tab and as the stand-in for a missing file

## 3. App icon
- [x] 3.1 `scripts/make-app-icon.swift` makes the icon from `AppIcon.pdf`, 64 px and up. Verify that running it writes `Resources/AppIcon.icns` with the macaw and without 16 and 32 px pictures
- [x] 3.2 Snapshot `app-icon-light` and `-dark`: the icon from the `.icns` at 16, 32, 64 and 128 px. Verify with `scripts/ux-snapshots.sh`
- [x] 3.3 Describe the icon, its source, how to export it and the script in `docs/design/design-system.md`; add `app-icon` and the later `app-icon-layered` to `docs/roadmap.md`. Verify that the documented command runs as written
- [x] 3.4 Ignore Affinity's `*.af~lock~` files. Verify with `git status`
- [x] 3.5 Check the built app's icon as macOS returns it at 16, 32, 64 and 128 px. Verify that there is no plate; the snapshots cannot show one, because macOS adds it only to a built app

## 4. Review
- [x] 4.1 `scripts/test.sh` passes
- [x] 4.2 Screen review of the menu bar, setup window and app icon snapshots in `ux-review.md`
- [x] 4.3 Live check in the running app: menu bar icon on and off, in a light and a dark menu bar, with its menu open, and next to the system's icons; app icon in Finder, Spotlight, the setup window and About. The crossed-out icon needs the switcher off: ask the user to switch Accessibility off and on again, or say that it was not seen. Seen by the user: the menu bar icon on and off, and the app icon. Not reported: the other menu bar appearance and the open menu
- [x] 4.4 `qa-review`, recorded in `qa.md`
