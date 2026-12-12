# AraUtils

Native macOS 26 (Apple Silicon) menu-bar utilities in Swift 6. First utility: a window switcher that goes through individual windows. See README.md, docs/development.md, docs/architecture.md and docs/roadmap.md.

## Commands

- `scripts/test.sh` — unit tests (Swift Testing; plain `swift test` fails without Xcode because of search paths).
- `scripts/build-app.sh [release|debug]` — builds and signs `build/AraUtils.app`. `scripts/run.sh [release|debug]` also relaunches it.
- `scripts/diagnose.sh` — reports AraUtils' own permissions and which private symbols resolve.
- `scripts/ux-snapshots.sh` — renders every surface from fixtures to `.build/ux-snapshots/*.png`.
- `scripts/readme-images.sh` — refreshes the README's pictures in `docs/images/` from the snapshots and the app icon.
- `scripts/live-check.sh` — runs the real window actions on a throwaway test app, with AraUtils' own permissions.
- `openspec validate <change> --strict` — validate a change.

## Rules

- Every behaviour change goes through OpenSpec (`openspec/changes/<name>/`), and every user-visible change through the `ux-design` skill's three gates (`ux.md`, then `ux-review.md` plan and screen reviews).
- Before archiving a change, or telling the user something works, run the `qa-review` skill (`qa.md`). Only behaviour seen in the real app counts as working; say plainly what was not seen.
- When a change adds or alters a user-visible feature, update README.md in the same change. It is a short showcase, not a manual: a new utility gets a brief section with a picture and at most four or five bullets, a smaller feature only a reworded bullet, or nothing. Keys, options and details go in that utility's page (`docs/window-switcher.md`), build details in `docs/development.md`. If the look changed, run `scripts/readme-images.sh`.
- `*Core` modules are pure: no AppKit, no IPC, fully unit-tested. System access sits behind the protocols in `SwitcherCore/Boundaries.swift`.
- Private macOS symbols only in `Sources/AraPlatform/PrivateSymbols.swift`, resolved with `dlsym`, always optional.
- Never block the main thread on Accessibility or capture calls; the summon path does no IPC.
- A failed query is "no answer", never "empty".
- No animation on the switcher's hot path. Visual values come from `AraDesign.Tokens`, mirrored in docs/design/design-system.md.
- Debug and release must look like the same app to macOS privacy permissions: same bundle id, signing certificate and path. Never ad-hoc sign or add a `.debug` bundle id; it makes the user grant permissions again.
- Never run the app's executable directly, or a copy of it: macOS then asks for permissions in the name of the app that owns the shell (Terminal, Claude). Use `scripts/run.sh`, `scripts/diagnose.sh` or `open`.
- MIT licence: never port code from GPL-licensed apps. Use them to learn macOS behaviour only.
- Features that need Accessibility or Screen Recording cannot be verified without a human granting the permission; say so explicitly rather than assuming they work.
