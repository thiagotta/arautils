# Design

## Context
`MenuBarIcon` returns an SF Symbol. `scripts/make-app-icon.swift` draws the app icon in code and writes the `.icns` that `build-app.sh` copies. The app has no resource bundle, and snapshot mode runs outside the app bundle. Look and numbers are in `ux.md`.

## Goals / Non-Goals
**Goals:** the artwork is the one source for both icons; a menu bar icon that is sharp at any scale; rebuilding the icon never brings the old one back.

**Non-Goals:** exporting from Affinity as part of the build. Affinity does not let scripts write files, and the build must work without it.

## Decisions

**1. Exported PDFs ship, not shapes in code.** `IconArt.af` has one artboard per icon, named like its file. An earlier version of this plan drew the bird in Swift; the user asked whether exporting would be better, and it is: the artwork can be edited where it was drawn, and there is no second copy to keep in step. PDF because AppKit draws it as vectors at any scale. The first PDFs were written from the shapes that were put into the artboards, not by Affinity's export, and compared with Affinity's picture of them.

**2. The menu bar icon is a single shape.** Gaps, gear and slash are real holes, not shapes in the background colour, because a template image uses only what is opaque. `MenuBarIcon` loads the file for the state from the bundle, sizes it to 18 pt and marks it as a template. If a file were missing, the old symbols stand in, since an item without a picture is invisible. The build stops if a file is missing.

**3. `make-app-icon.swift` reads `AppIcon.pdf`** and adds only the margin and the shadow. The old drawing is deleted.

**4. The `.icns` has no picture under 64 px.** Tried with test bundles on this Mac: with 16 and 32 px pictures, macOS puts the icon on a grey plate at those sizes, however exactly the body sits on the pixel grid and with or without a shadow. With 64 px and up it uses the icon as it is. This is observed, not documented, so it is checked again on the built app.

**5. Still an `.icns`, not a layered icon.** A layered icon needs Xcode's `actool`, and the project builds without Xcode. Xcode is on this Mac, so a later change can compile the layers once and commit the result.

AltTab was not consulted; nothing here depends on its behaviour.

## Risks / Trade-offs
- [macOS keeps showing the old icon from its cache] → It usually refreshes when the app is replaced. If not, note what helped in `qa.md`; do not clear system caches from a script.
- [Artwork changed but not exported, or exported under another name] → The steps and names are in `docs/design/design-system.md`.
- [A later macOS plates the icon again] → The layered icon is the lasting answer.
- [Dark and tinted icon styles are up to macOS] → Look at them once and record what was seen.
