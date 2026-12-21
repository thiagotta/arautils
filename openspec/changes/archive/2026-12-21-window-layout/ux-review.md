# UX review: Arrange windows with the keyboard

## Plan review — 2026-12-17
Reviewed: proposal.md, specs (window-layout, settings, switcher-session), design.md, tasks.md against ux.md.

| # | Severity | Finding | Why it matters | Resolution |
|---|---|---|---|---|
| 1 | Major | The no-permission state of the Keyboard page was in ux.md but had no scenario. | A state without a scenario is not built or tested, and the user would see a working-looking page whose keys do nothing. | Fixed in specs/settings: scenario "Without Accessibility". |
| 2 | Minor | In the switcher, ⇧ pressed *before* ⌃ still steps back, then ⌃→ moves the newly selected window. | A wrong window moves. People usually press modifiers together, and the spec covers ⌃ first. | Left for the implementer: if 5.3 shows it happening, treat ⇧ followed within 0.1 s by a layout modifier as part of the layout key. |
| 3 | Minor | ⌃⌥↓ from fill goes back to before, and a second press minimises. Pressed once too often, the window disappears into the Dock. | It's a slip, but easy to recover from, and Windows behaves the same. | Keep; mention in docs/window-layout.md. |
| 4 | Minor | Apps that ignore position and size writes are refused by read-back (design risks), not by a spec scenario. | The user hears the alert sound, which is right, but it isn't tested as a behaviour. | Implementer: cover it in live check 5.2 if the test app can refuse. |
| 5 | Minor | A window of a hidden app, arranged from the switcher, moves while it stays hidden. The spec says nothing about this. | Unsurprising, but unspecified. | Accept; mention in docs. |
| 6 | Polish | The empty field says "Add Keys", while the design system's empty shortcut field says "Add Shortcut". | Small inconsistency. | Keep "Add Keys": what is recorded here is not a single shortcut. Note it in the design-system pattern. |
| 7 | Polish | No VoiceOver custom actions on tiles for layout. | VoiceOver users have the global keys. | Possible follow-up together with `window-layout-assist`. |

Checked and found consistent:
- Every cell of the flow table maps to a requirement scenario or a table-driven test (task 1.3).
- Refusals, hung apps, own windows, exceptions, permission and display changes all have scenarios.
- Budgets have signposts (3.1, 5.3).
- Fixtures cover every page state (4.3).
- Multiple displays are covered in tests, and qa must say whether they were seen live.
- Stage Manager and gaps are out of scope in the proposal.

Open after review: findings 2–7 (Minor and Polish) for the implementer.

## Screen review — 2026-12-17
Build: 571b245 + uncommitted window-layout changes. Snapshots: `settings-layout`, `-changed`, `-off`, `-recording`, `-refused`, `-held-elsewhere`, `-no-permission` (light and dark), `window-settings-layoutKeys`, `onboarding-all-granted`.

| # | Severity | Screen | Finding | Why it matters | Resolution |
|---|---|---|---|---|---|
| 1 | Polish | settings-layout | The legend's keys are spaced ("⌃⌥ ←  →"); the field says "⌃⌥ Arrows". | Both read clearly; the field is the control, the legend is the reference. | Keep. |
| 2 | Polish | window-settings-layoutKeys | The sidebar is blank offscreen, as on every page. | It is a limit of offscreen rendering (glass); not new. | None. |

The page fits without scrolling. Problems replace the second line as the design system says. The Allow… button appears only without the permission.

### Measured
| Interaction | Target | Measured | How |
|---|---|---|---|
| Press → window at its place | ≤ 50 ms | 1–9 ms per step, 33 ms for three quick presses | `live-check.sh layout`, through the feature (no key press) |
| Key → handler done on main | ≤ 1 ms | not measured with keys | `layout.key` signpost exists; needs a real press |
| Summoning the switcher | unchanged | unchanged by construction: no session keys with the default ⌥⇥ and ⌃⌥ | Read |

### Verified live
- Arranging real windows of another app through Accessibility: halves, quarters, fill, back to before, minimise, fixed size, refusal with no neighbour screen.
- An own window moved without Accessibility.
- The running copy registered all eight keys (nothing refused in the log).

### Not verified
Real key presses, the switcher path, two screens, Reduce Motion (there is no motion), Increase Contrast and VoiceOver on the new page. See qa.md, "For the user to check".

### Deferred
None.
