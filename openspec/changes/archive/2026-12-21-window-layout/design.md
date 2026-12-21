# Design

## Context
- See proposal.md for why; the behaviour is in `specs/window-layout/spec.md`, the transitions in `ux.md` (Flow).
- What exists: global Carbon hot keys (`HotkeyCenter`), let go by `ShortcutControl` while recording and in excepted apps; the window catalog knows the focused window without asking any app; `WindowOperator` already acts on windows through Accessibility off the main thread, under the global 1 s AX timeout; `ScreenLocator` reads window frames from the WindowServer (about 0.5 ms, no app involved); `AppWindows` knows AraUtils' own windows.
- Constraints: `*Core` pure; no blocking IPC on the main thread; no private symbols needed.

## Goals / Non-Goals
**Goals:** a pure, exhaustively tested transition table and frame geometry; a key press handled on the main thread without asking any app; correct results under quick repeated presses and slow apps.

**Non-Goals:** dragging (`window-layout-drag` will reuse `LayoutCore`'s geometry), animation, gaps, Stage Manager strips, persisting remembered frames across launches.

## Decisions

**1. A new vertical slice.** `LayoutCore` (pure) and `LayoutPlatform` (AppKit/AX), composed by `LayoutFeature` in the executable. `LayoutCore` does not know `WindowID`; windows are keyed by their WindowServer number (`UInt32`), which `WindowID` wraps. The arrow direction (`Arrow`: left, right, up, down) goes into `AraCore` because `SwitcherCore` needs it too.
*Alternative:* put it all in `SwitcherCore`/`SwitcherPlatform` — but layout works without the switcher, and the drag change will grow it; a slice keeps the switcher from becoming the app.

**2. One coordinate space.** Everything in `LayoutCore` is in global top-left coordinates, those of Accessibility and the WindowServer. `LayoutPlatform.Screens` converts `NSScreen.frame`/`visibleFrame` (bottom-left, primary screen's height) once per press. `Screen` = id, frame, usable frame.

**3. Placement and transitions.** `Placement` = free, half(side), quarter(row, side), fill. `LayoutPlanner.step(from:key:screen:screens:) -> Outcome` where `Outcome` = place(frame, placement, screen) · restore · minimize · nothing · refuse. A table-driven test covers every cell of the ux.md table and every ⇧ direction, with one, two side-by-side, two stacked and three screens, including different sizes and a screen with a gap in the arrangement.
- *Travel order* for ← → is the screens sorted by midX (ties by midY), cycling. *Direction* for ⇧ is the nearest screen whose centre lies that way, preferring those that overlap the window's screen on the other axis; no cycling.
- *Frames* are split from the usable frame with integer rounding; the left column takes the extra point, so two halves always meet exactly.
- Informed by Windows' Win + arrow behaviour (observed as a user, no code involved) and macOS' own tiling for the usable area.

**4. Recognising the placement.** `LayoutMemory` keeps per window: the frame from before (restore), and the last arrangement (placement, screen id, frame requested, frame received). At a press, the window's current frame (from the WindowServer, `ScreenLocator.frames`) is compared:
1. equal (±2 pt) to the last frame received → that placement;
2. else equal (±2 pt) to the frame some placement would give on its screen → that placement;
3. else free, and the remembered placement is dropped (the user moved it), the restore frame replaced at the next arrangement.

Its screen is the one holding the window's centre, else the one it overlaps most. The second rule makes windows arranged by macOS' tiling or before launch recognisable; the first absorbs apps that resize in steps. Restore frames are kept until the catalog reports the window closed.

**5. Quick presses.** While a request for a window is under way, the next press starts from the *intended* outcome of the previous one, not from the WindowServer frame (which may not have moved yet). Requests per window run on one serial queue; a pending request that a newer one supersedes is dropped before it starts. So ← ← ← quickly makes at most two moves of the window, and ends where three steps lead.

**6. Applying a frame (`WindowMover`, background).** For the AX element of the window:
1. If the app element has `AXEnhancedUserInterface` on (set by assistive tools, it makes apps animate and lag), switch it off for the move and back on afterwards. Public attribute, also used by MIT-licensed window managers; learned from their behaviour, not their code.
2. If size is not settable: set position only, aligned (decision 7).
3. Else set size, position, size: the first size keeps a window moving to a smaller screen from being clamped by its old one, the second catches apps that limit size by position.
4. Read back position and size. If the size differs from the target, align (decision 7) and set the position once more.
5. Report the received frame to the main actor, which records it in `LayoutMemory`.
Minimise uses `kAXMinimizedAttribute`. Full screen is checked first (`AXFullScreen`) and refused. A timeout counts as accepted, as in `WindowOperator`.

**7. Alignment is pure.** `LayoutPlanner.align(size:target:placement:usable:)` puts a window of a given size against the target's outer edges (left half → left; top-right quarter → top and right; fill → centred), centred on any axis without an outer edge, then clamps into the usable frame where it fits. Unit-tested; the mover calls it.

**8. Own windows.** If the target is one of `AppWindows`, `NSWindow.setFrame` on the main actor with the same planner and alignment (resizability from `styleMask`); no AX, as for the other actions.

**9. The target window.** Global keys: `CatalogProviding.focusedWindow`; nil → refuse. Switcher: the selected snapshot, through a new `WindowArranging` boundary in `SwitcherCore` (`arrange(_ arrow: Arrow, otherScreen: Bool, window:, completion: (Bool) -> Void)`), implemented by `LayoutFeature`. The coordinator treats it like `WindowActing`: disarm, re-arm on refusal; minimised snapshots and apps without windows are refused in the core before asking.

**10. Keys.** `LayoutShortcuts` (in the executable, like `CaptureShortcuts`) registers the eight combinations (modifiers × arrows, ±⇧) through `HotkeyCenter`. It lets go of them while a shortcut is recorded and while an excepted app is in front, and collects those macOS refuses for the settings warning. It runs only while the switcher runs, because the target window comes from the switcher's catalog and both need Accessibility. While the switcher panel is visible, the global handler hands the press to the switcher instead of the window in front. If the switcher's hold modifiers are not all among the layout modifiers (e.g. ⌘⇥ held with ⌃⌥), `SwitcherKeyboard` additionally registers hold ∪ layout modifiers × arrows (±⇧) as session keys. Rules (decision 11) guarantee these never equal the switcher's own ⌥↑/⌥↓. In the switcher, the press is a `WindowAction.arrange`, so it goes through the same disarm and re-arm path as the other actions.
Carbon hot keys do not auto-repeat a held key unless asked, which gives "one press, one step".

**11. Rules for modifiers.** `LayoutSettings.problem(with:switcherModifiers:others:system:)` in `LayoutCore`, pure: fewer than two of ⌃⌥⌘ · ⇧ · equal to or a subset of a switcher shortcut's modifiers · another AraUtils shortcut with an arrow · macOS uses any of the eight combinations (`SystemShortcuts`). `SwitcherSettings.problem` gains `layoutModifiers` and a new problem when a switcher shortcut's modifiers include them all. The recorder gets a modifier-only mode (`ShortcutPurpose.layout`): only an arrow completes a recording, other keys are ignored.

**12. ⇧ in the switcher.** The modifier watcher already reports ⇧ going down; the coordinator ignores it for stepping back when a layout modifier outside the hold modifiers is down at that moment.

**13. Settings value.** `LayoutSettings { modifiers: Modifiers? }`, default ⌃⌥, nil = off, stored by `SettingsStore` under its own key; an invalid stored value counts as the default.

## Risks / Trade-offs
- [Another window manager (Rectangle and others) uses ⌃⌥ + arrows] → registration fails for those keys only; the page names them; the user picks other modifiers or quits the other app.
- [WindowServer frame and AX frame disagree briefly after a move] → decision 5 uses intended outcomes while a request is under way.
- [Apps that refuse to move or resize at all (some Electron and Java windows)] → read-back shows no change; counted as refused (alert sound) when neither position nor size changed.
- [Screens with separate Spaces: a window moved to another screen joins that screen's current Space] → that is the expected result; noted in docs.
- [⇧ pressed before ⌃ in the switcher still steps back] → the spec covers ⌃ first; users press modifiers together in practice. Listed in the plan review.
- [Wrapping from the last screen to the first may surprise] → follows Windows; reconsider after use.
- Multi-display behaviour cannot be fully seen live on a single-display machine; the planner tests cover arrangements, and `qa.md` must say what was seen.

## Migration Plan
New settings key; absent means ⌃⌥ on. Users who already run another tool with ⌃⌥ + arrows see the warning on the Keyboard page; nothing else changes. Rollback: remove the keys (✕) or revert the change.
