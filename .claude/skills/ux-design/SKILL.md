---
name: ux-design
description: UX and visual design gatekeeper for AraUtils, a native macOS 26 utility app. Use this skill BEFORE implementing any user-facing feature (to produce a modern design brief), whenever an OpenSpec change is proposed or updated (to review the plan for usability and UX flow), and AFTER a feature is built (to capture and review the real screens). Trigger for any new or changed panel, window, menu, settings pane, onboarding or permission prompt, keyboard flow, animation or user-visible copy; for openspec propose/apply/archive on anything a user sees or touches; and for requests like "how should this look", "review the UX", "does this look right", "polish this" — even when the user never says "UX" or "design".
---

# UX design for AraUtils

AraUtils is a set of keyboard-driven macOS utilities (window switcher first, screenshot tools later). Utilities like these are used hundreds of times a day and live in muscle memory, so the bar is different from a typical app: **speed, predictability and calm matter more than decoration**. A switcher that is beautiful but appears 80 ms late, or moves a tile the user was aiming for, is a bad design.

This skill is a gate with three checkpoints tied to the OpenSpec lifecycle. Each produces a short written artifact in the change folder so decisions are reviewable later.

| Gate | When | Output | Blocks |
|---|---|---|---|
| 1. Design | Before or while writing the proposal | `openspec/changes/<change>/ux.md` | writing `tasks.md` |
| 2. Plan review | After proposal, specs, design and tasks exist | `## Plan review` in `openspec/changes/<change>/ux-review.md` | starting implementation |
| 3. Screen review | After the feature builds and runs | `## Screen review` in the same `ux-review.md` | archiving the change |

A change with no user-visible surface (pure refactor, build tooling) skips all three; say so in one line in the proposal rather than writing empty artifacts.

## Product principles

Judge every decision against these. When two conflict, the earlier one wins.

1. **Instant.** Hot-path interactions (summon, move selection, commit, dismiss) respond within one or two frames. Never animate something the user must wait for. Anything slow (thumbnails, icons) fills in after the UI is already usable.
2. **Predictable.** The same keystrokes always produce the same result. Order is stable while the UI is open; nothing reflows under the cursor or selection. Defaults match what macOS users already expect (Cmd-Tab semantics, Escape cancels, arrows move).
3. **Keyboard first, pointer complete.** Every action is reachable from the keyboard without leaving the home row where possible; every action is also reachable by pointer. Neither path is a second-class citizen.
4. **Quiet.** The utility is a guest on the user's screen. Use system materials, system type and the user's accent colour. No branding inside working surfaces, no badges or tips competing with content.
5. **Native to macOS 26.** Liquid Glass materials, concentric corner radii, SF Pro and SF Symbols, standard controls in settings. If AppKit or SwiftUI ships a control for it, use that control. See `references/macos-26-design-language.md`.
6. **Honest about state.** Minimised, hidden, full-screen, other-Space and unresponsive states are visible at a glance. Missing permissions are explained in plain words with one clear action.
7. **Accessible by default.** Works with Reduce Motion, Reduce Transparency, Increase Contrast, larger text, VoiceOver and both appearances. These are checked, not assumed.
8. **Few settings, good defaults.** Add a preference only when reasonable users genuinely differ. Every preference is a permanent cost in testing and in the settings window.

## Shared design system

`docs/design/design-system.md` in the repo is the single source of truth for tokens (spacing, radii, type, colour roles, motion durations) and reusable patterns (HUD panel, settings pane, permission prompt). Read it before every gate. Gate 1 extends it when a feature needs something new; code reads tokens from the `DesignSystem` Swift module so that the document and the code cannot drift silently. If the file does not exist yet, creating it is the first job of Gate 1.

## Gate 1 — Design before building

Goal: decide what the user sees and does before any code shapes it by accident.

1. Read `docs/design/design-system.md`, the relevant specs under `openspec/specs/`, and `references/macos-26-design-language.md`.
2. Write down the user's job in one sentence and the two or three moments that matter most (for a switcher: summon, scan, commit).
3. Sketch the flow as a state list: entry points, each state, each transition and what triggers it, every exit. Include the unhappy paths: nothing to show, one item, far too many items, permission missing, target app hung.
4. Specify the surface: layout with real numbers from the design tokens, content of each element, type styles, materials, selection and hover treatment, both appearances.
5. Specify input: full keyboard map, pointer behaviour, what happens to keystrokes the surface does not handle.
6. Specify motion: what animates, duration, and what it becomes under Reduce Motion. Default to no animation on the hot path.
7. Specify copy: every user-visible string, in sentence case, plain words.
8. State budgets: latency targets for each hot-path interaction and how they will be measured.
9. When a visual would settle a question faster than prose, produce a mock (inline SVG or an HTML mock is fine) and view it before committing to numbers.
10. Record alternatives considered and why they lost, briefly.

Write the result to `ux.md` using the template in `references/templates.md`. Verify any API or material name against the installed SDK headers rather than memory; macOS 26 design APIs are recent and easy to misremember.

Exit when a developer could build the surface from `ux.md` without making a design decision.

## Gate 2 — Review the plan

Goal: catch usability problems while they are still cheap, by reading the plan as a sceptical user would.

1. Re-read `ux.md`, then the change's `proposal.md`, `specs/**/spec.md`, `design.md` and `tasks.md` from disk.
2. Walk each flow from `ux.md` through the specs scenario by scenario. Every state and transition should have a scenario; every scenario should be reachable in the flow. Mismatches are findings.
3. Work through the plan checklist in `references/review-checklists.md`.
4. Check that `tasks.md` contains the work the design implies: empty and error states, accessibility, both appearances, the snapshot fixtures for Gate 3, latency measurement.
5. Record findings with a severity (below). Fix Blockers and Majors in the artifacts themselves, then note the fix beside the finding. Leave Minor and Polish items listed for the implementer.

Exit when no Blocker or Major finding remains open.

## Gate 3 — Review the built screens

Goal: judge what was actually built, with evidence, not what the code suggests it looks like.

1. Build, then render the snapshot gallery: `scripts/ux-snapshots.sh`. It launches the app's snapshot mode with fixture data and writes PNGs to `.build/ux-snapshots/` covering each surface in light and dark with several content volumes. If a new surface has no fixtures yet, add them first; a surface that cannot be snapshotted cannot be reviewed.
2. Open every PNG with the Read tool and look at it properly. Compare against `ux.md` numbers and the screen checklist in `references/review-checklists.md`: hierarchy, alignment, spacing rhythm, truncation, contrast, selection visibility, state badges, both appearances.
3. Exercise the live app when the session allows it (launch the built bundle; drive it with the keyboard; capture with `screencapture` or computer-use). Snapshots cannot show materials over real wallpapers, focus behaviour, timing or motion, and they draw prominent (blue) buttons as plain grey ones, so check button emphasis in the code; for the rest, so say plainly which of these were verified live and which were not.
4. Check the latency budgets using the app's signposts or log timings, and record the measured numbers.
5. Toggle the accessibility settings that the design claims to support and re-check, or state that this was not possible in the session.
6. Record findings with severity and the screenshot they refer to. Fix Blockers and Majors in code and re-capture. Anything deferred becomes a named follow-up change, not a silent omission.

Exit when no Blocker or Major finding remains open and the review states what was and was not verified.

## Severity

- **Blocker** — the feature fails its job or harms the user: wrong window focused, keystroke lost or leaked, unreadable content, a trap with no exit.
- **Major** — a principle above is clearly violated: visible lag, reflow under selection, state not shown, inaccessible, non-native control where a native one exists.
- **Minor** — correct but rough: misalignment, inconsistent spacing, awkward copy, weak contrast that still passes.
- **Polish** — optional refinement.

Write findings as: severity, what was observed, why it matters to the user, the proposed change. One line each when possible. Praise is unnecessary; a short "what works" list is useful only when it protects a good decision from later churn.

## References

- `references/macos-26-design-language.md` — materials, type, spacing, radii, colour, motion, accessibility, and patterns for HUD panels, menu bar items, settings and permission prompts. Read during Gate 1.
- `references/review-checklists.md` — the plan checklist (Gate 2) and screen checklist (Gate 3).
- `references/templates.md` — templates for `ux.md` and `ux-review.md`.
