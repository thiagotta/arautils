# Review checklists

Use these as prompts for thinking, not as forms to fill in. Report only what you find; do not list items that passed.

## Plan checklist (Gate 2)

**Flow**
- Is there exactly one obvious way to start, and is it the fastest one? Are all exits covered (commit, cancel, click outside, focus lost, app quit, display change, sleep)?
- What does the user see in the first frame, and is that enough to act on?
- Is every state in `ux.md` covered by a spec scenario, including zero items, one item, and far more items than fit?
- Can the user always undo or back out? Is any destructive action (close window, quit app) guarded against a slip of the finger without adding a confirmation on the hot path?

**Input**
- Is the full keyboard map written down? Does it collide with system shortcuts or with keys the frontmost app needs?
- What happens to keys the surface does not handle: swallowed, passed through, or dismissing? Is that what a user would expect?
- Do modifier-hold gestures behave correctly when the user releases keys in a different order, taps very quickly, or holds for a long time?
- Does pointer hover fight with keyboard selection?
- Are keyboard layouts other than US considered (Tab and Escape are safe; letter shortcuts are not)?

**State and feedback**
- Is every important state visible (minimised, hidden, full screen, other Space, unresponsive app)?
- Is there feedback for every action within the latency budget? What does the user see if something takes longer?
- If the feature needs a permission, what is the experience without it, on first launch and after revocation?

**Predictability**
- Is ordering defined and stable while the surface is open? What happens when a window opens or closes underneath it?
- Do defaults match macOS conventions and the nearest system feature?
- Does anything depend on timing the user cannot see?

**Scope and settings**
- Is each new preference justified by real differences between users? Could a better default remove it?
- Does the change stay consistent with existing arautils surfaces and tokens? Does it add a token or pattern that should live in the design system?

**Accessibility and reach**
- Are Reduce Motion, Reduce Transparency, Increase Contrast, VoiceOver labels and both appearances in the tasks?
- Multiple displays, different scale factors, the notch, Stage Manager, full-screen Spaces: which matter here, and are they addressed or explicitly out of scope?

**Copy**
- Is every user-visible string written, in sentence case and plain words? Would it make sense to someone who has never heard of the Accessibility API?

**Verifiability**
- Do tasks include snapshot fixtures for each state so Gate 3 can review them?
- Is there a way to measure each latency budget?

## Screen checklist (Gate 3)

Look at each snapshot at full size, then again as a thumbnail to judge hierarchy.

**First impression**
- In one second, is it clear what is selected and what the options are?
- Does it look like it belongs on macOS 26 next to Spotlight and the system switcher?

**Layout**
- Do measured paddings, gaps and sizes match the tokens in `ux.md`? Are edges and baselines aligned? Is spacing rhythm consistent?
- Are corner radii concentric? Are hairlines crisp at 2x?
- Does the panel stay centred and inside the visible frame at every content volume? Does the selected item stay fully visible when scrolling?

**Content stress**
- One item, a typical handful, a full screen's worth, and overflow.
- Very long and very short titles, titles in non-Latin scripts and with emoji, apps with no title.
- Extreme thumbnail aspect ratios (ultra-wide, tall, tiny) and missing thumbnails or icons: do the slots hold their size?

**Colour and material**
- Light and dark appearance. Over a bright, a dark and a busy backdrop when verified live.
- Is selection unmistakable in each case? Is secondary text still readable?
- Text contrast at least 4.5:1 against the worst case.

**State**
- Are minimised, hidden, full-screen and other-Space states distinguishable at a glance, and consistent in position?
- Do empty and permission-missing states read as intentional?

**Behaviour (live only)**
- Does summoning feel instant? Does a quick tap-and-release switch without a visible flash?
- Is the previously frontmost app still frontmost until commit? Does Escape restore exactly the prior state?
- Do keys ever leak into the app underneath, or get stuck after dismissal?
- Does anything reflow or flicker as thumbnails arrive?
- Hover, click, scroll and click-outside all behave as specified.

**Accessibility (live only)**
- Reduce Transparency, Increase Contrast and Reduce Motion each produce a deliberate result.
- VoiceOver reads the selected item sensibly.

**Measured**
- Record each latency budget with the measured value and how it was measured.

State clearly at the end which of the live-only groups were verified and which were not possible in the session.
