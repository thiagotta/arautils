# Development

Requirements: macOS 26 on Apple Silicon. AraUtils is built with Swift 6 and Swift Package Manager; the Command Line Tools are enough, Xcode is not needed.

```bash
scripts/make-signing-identity.sh   # once: local signing identity so permissions survive rebuilds
scripts/run.sh                     # build, sign and launch build/AraUtils.app
scripts/test.sh                    # unit tests
scripts/ux-snapshots.sh            # render every screen from fixtures to .build/ux-snapshots
scripts/readme-images.sh           # refresh the README's pictures in docs/images
```

## Signing

The identity script asks for your login password once, so that `codesign` can use the key without a dialog at every build. If macOS keeps asking while building, run it again. Debug (`scripts/run.sh debug`) and release builds share one bundle id, certificate and path, so you grant permissions once. The build stops rather than fall back to ad-hoc signing, which would make macOS ask again after every rebuild.

## Looking into problems

```bash
scripts/diagnose.sh
log stream --level debug --predicate 'subsystem == "app.arautils"'
```

## Where things are

- [architecture.md](architecture.md) — modules, data flow, concurrency and testing strategy.
- [research/window-switching-on-macos.md](research/window-switching-on-macos.md) — how macOS behaves for a window switcher, which informed the design.
- [design/design-system.md](design/design-system.md) — visual tokens and patterns.
- [roadmap.md](roadmap.md) — iterations, shipped and planned.
- [openspec/](../openspec/) — behaviour specs and change history ([OpenSpec](https://github.com/Fission-AI/OpenSpec)).
- [ux-design](../.claude/skills/ux-design/SKILL.md) — the UX gate every user-facing change passes through.
- [qa-review](../.claude/skills/qa-review/SKILL.md) — the QA review, from a user's side, before a change is called done.

## Undocumented macOS functions

AraUtils uses a few (to identify windows, to focus a specific window and to take over ⌘⇥), so it is not sandboxed and cannot be distributed through the Mac App Store. They are isolated in `Sources/AraPlatform/PrivateSymbols.swift` and resolved at run time.
