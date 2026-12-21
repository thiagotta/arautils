# Proposal

## Why

Many captures are taken to show someone something: an arrow at the button, a box round the number, a word of explanation, a hidden email address. Today the user pastes the capture into another app to mark it up, or sends it unmarked. This is step S5 of `docs/screen-capture-roadmap.md`, the last of Shottr's everyday basics.

## What Changes

- Clicking the picture in the corner, or Edit in a pin's menu, opens the capture in an editor window.
- Six tools: Pen (chosen at first, for circling and underlining), Crop, Arrow, Box, Text and Cover, plus Select to move, recolour or delete what was drawn. Six colours, three sizes. Undo and redo for every step.
- Cover fills with the colour around it, and the covered pixels are gone from the result.
- Copy, Save (a new file), Pin, and Done (copy and close). Closing with changes not copied asks first.
- AraUtils gains an Edit menu (Undo, Redo, Cut, Copy, Paste, Delete, Select All) while one of its windows is in front.

Out of scope, with the change that covers it:
- Highlighter, step counter, spotlight, ovals, pixelate: `capture-annotations`.
- Opening the editor after every capture, or with a shortcut: later, if asked.
- Handles to resize shapes: later, if missed.

## Capabilities

### New Capabilities
- `capture-editor`: marking up a capture and getting it out again.

### Modified Capabilities
None. Opening from the corner and from a pin is specified in the new capability.

## Impact

- `CaptureCore`: the editor as values (`EditorDocument`, `Annotation`, `Editor` with tools, selection, undo); the cover's colour from edge pixels; tested without AppKit. The coordinator opens the editor for the capture in the corner and delivers an edited capture like a new one.
- `CaptureUI`: the editor window, toolbar, canvas and text field; one renderer for the screen and the result.
- Executable: wiring to the clipboard, the folder and pins; the Edit menu; snapshots; a live check; docs. No settings, no permission, no dependency.
