# AraUtils

Small, fast, native utilities for macOS, in one menu-bar app.

| Utility | Status |
|---|---|
| **Window switcher** — ⌥⇥ through individual windows in most-recently-used order, like AltTab | In progress (see [roadmap](docs/roadmap.md)) |
| **Screenshot tools** — capture, annotate and pin, in the spirit of Shottr | Planned |

Requirements: macOS 26 on Apple Silicon. Built with Swift 6 and Swift Package Manager; the Command Line Tools are enough, Xcode is not needed.

## Using the switcher

| Keys | Action |
|---|---|
| ⌥⇥ | Switch to the previous window (tap), or open the switcher (hold ⌥) |
| ⇥ / → while holding ⌥ | Next window |
| ⇧ / ⇧⇥ / ← while holding ⌥ | Previous window |
| Release ⌥ | Switch to the selected window |
| Escape | Cancel |
| W, M, F while holding ⌥ | Close (with its tabs), minimise or make full screen the selected window |
| H, Q while holding ⌥ | Hide or quit its app |

With the pointer: click a window to switch to it, use the buttons on its tile, or middle-click to close it. After an action the ring is grey, and releasing ⌥ leaves you where you were.

Settings (menu bar icon, or open AraUtils again) has the shortcuts, which windows are listed, their size and delay, exceptions for apps, and starting at login.

Two more shortcuts can be added there: one for the windows of the active app and one for the windows on the screen you are working on. ⌘⇥ can be used as well: AraUtils then replaces the macOS app switcher while it runs, and gives it back when it ends, even after a crash.

AraUtils needs the **Accessibility** permission to see and focus windows. It asks on first launch and starts working as soon as you allow it.

## Build and run

```bash
scripts/make-signing-identity.sh   # once: local signing identity so permissions survive rebuilds
scripts/run.sh                     # build, sign and launch build/AraUtils.app
scripts/test.sh                    # unit tests
scripts/ux-snapshots.sh            # render every screen from fixtures to .build/ux-snapshots
```

The identity script asks for your login password once, so that `codesign` can use the key without a dialog at every build. If macOS keeps asking while building, run it again. Debug (`scripts/run.sh debug`) and release builds share one bundle id, certificate and path, so you grant permissions once. The build stops rather than fall back to ad-hoc signing, which would make macOS ask again after every rebuild.

Useful while developing:

```bash
scripts/diagnose.sh
log stream --level debug --predicate 'subsystem == "app.arautils"'
```

## How it is organised

- [docs/architecture.md](docs/architecture.md) — modules, data flow, concurrency and testing strategy.
- [docs/research/alttab-analysis.md](docs/research/alttab-analysis.md) — how AltTab works, which informed the design.
- [docs/design/design-system.md](docs/design/design-system.md) — visual tokens and patterns.
- [docs/roadmap.md](docs/roadmap.md) — iterations, shipped and planned.
- [openspec/](openspec/) — behaviour specs and change history ([OpenSpec](https://github.com/Fission-AI/OpenSpec)).
- [.claude/skills/ux-design/](.claude/skills/ux-design/SKILL.md) — the UX gate every user-facing change passes through.
- [.claude/skills/qa-review/](.claude/skills/qa-review/SKILL.md) — the QA review, from a user's side, before a change is called done.

## Notes

AraUtils uses a few undocumented macOS functions (to identify windows, to focus a specific window and to take over ⌘⇥), so it is not sandboxed and cannot be distributed through the Mac App Store. They are isolated in `Sources/AraPlatform/PrivateSymbols.swift` and resolved at run time.

## Acknowledgements

The switcher's behaviour is modelled on [AltTab](https://github.com/lwouis/alt-tab-macos) (GPL-3.0). AraUtils shares no code with it; its source was studied to learn how macOS behaves. The technique for making a specific window key comes from [yabai](https://github.com/koekeishiya/yabai) (MIT).

## Licence

[MIT](LICENSE)
