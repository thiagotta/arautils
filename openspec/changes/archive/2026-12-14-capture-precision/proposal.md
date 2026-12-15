# Proposal

## Why

A capture that is one pixel off has to be taken again, and on a Retina display the hand cannot see where one pixel ends. `capture-area` freezes the screen so that the pixels stand still; this change makes them usable: see them, aim at them, correct by a key, and take the same area again. It is step S3 of `docs/screen-capture-roadmap.md`.

## What Changes

- A magnifier beside the pointer shows the frozen pixels at 8 pt each, with a grid, while choosing an area.
- While dragging: Space held moves the selection, ⇧ makes it square, ⌥ grows it from the centre, arrow keys move the pointer by one pixel.
- An area can be selected by keyboard alone: arrow keys move the pointer, Return marks each corner. Return also captures the window under the pointer.
- "Adjust before capturing" (off at first): releasing shows handles; the selection can be moved and resized by pointer and keys, and Return captures.
- "Capture Previous Area" in the menu, with a shortcut that is not set at first, captures the last area again at once.
- The settings page gets the third shortcut and a "Selecting" group with the two switches.

Out of scope, with the change that covers it:
- Colours, distances and coordinates in the magnifier: `capture-measure`.
- Acting on the picture in the corner: `capture-thumbnail`.
- One area across two displays: not planned.

## Capabilities

### New Capabilities
None.

### Modified Capabilities
- `screen-capture`: the magnifier, shaping the selection while dragging, selecting by keyboard, adjusting before capturing, the previous area; cancelling while adjusting.
- `settings`: the third shortcut and the "Selecting" group.
- `app-shell`: Capture Previous Area in the menu.

## Impact

- `CaptureCore`: the machine gains keys, modifiers and an adjusting state; new pure geometry for square, centre, moving, handles and nudging; the previous area in the settings.
- `CaptureUI`: magnifier and handle layers, keys up and down, modifier changes, cursors per handle.
- `CapturePlatform`: moving the pointer for keyboard selection.
- Executable: the third shortcut, the menu item, the settings rows, snapshots and live checks.
- No new permission and no dependency. The switcher is not touched.
