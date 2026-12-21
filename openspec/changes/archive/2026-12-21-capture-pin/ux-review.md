# UX review: pinning a capture

## Plan review — 2026-12-21
Reviewed: proposal.md, specs (capture-pin, capture-output, app-shell), design.md and tasks.md against ux.md.

| # | Severity | Finding | Why it matters | Resolution |
|---|---|---|---|---|
| 1 | Major | ux.md had the pin take the keyboard when clicked, but nothing said how the keyboard goes back. | Escape typed for the app underneath would close the pin instead, and the user would not know why. | Fixed: the spec's "Close with the keyboard" returns it; ux.md says clicking elsewhere gives it back; a non-activating key panel never makes AraUtils active. |
| 2 | Major | No scenario for a pin's display going away, and none for full-screen captures. | A pin off screen cannot be closed. | Fixed: both are scenarios; placement keeps it inside a visible frame. |
| 3 | Minor | Pins can be lost behind full-screen apps or on many desktops. | The user may not find one again. | Fixed in scope: they join all desktops; Close All Pins in the menu. |
| 4 | Minor | A pin over the place it was captured could look like the real window. | Clicks meant for the app land on the pin. | Accepted: outline, shadow and the close button under the pointer; the user just pinned it. Look again in use. |
| 5 | Polish | No opacity. | Overlaying a design for comparison is a known use. | Accepted: out of scope until asked. |

Checked: every state of the flow has a scenario or a line in ux.md; snapshots and the live check are in tasks; keys are layout-independent (Escape, ⌘W, ⌘C, ⌘0).

Open after review: none that blocks.

This review was done by the session that wrote the plan, not by a second pair of eyes.

## Screen review — 2026-12-21
Seen: snapshots `pin`, `pin-hovered`, `pin-small` and the corner with Pin, light and dark; the live app, by the user.

| # | Severity | Finding | Why it matters | Resolution |
|---|---|---|---|---|
| 1 | — | The pin stands exactly over the area it came from (live check: same frame to the point); outline and shadow set it apart from the window beneath. | Finding 4 of the plan review did not happen in use. | Kept. |
| 2 | Minor | The close button shows only under the pointer. | A user who never points at it relies on Escape or the menu. | Accepted: the user found it; the menu and Close All Pins cover the rest. |

Measured: scroll resize 17–19 ms; ⌘C copies at full size.
Not verified: VoiceOver, Increase Contrast, two displays.
