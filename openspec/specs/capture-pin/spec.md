# capture-pin Specification

## Purpose

Keep a capture floating above other windows as a reference while the person works, until they close it.

## Requirements

### Requirement: Pinning a capture
The Pin button in the corner SHALL put the capture in a borderless window that stays above other windows, on every desktop and over full-screen apps, and SHALL remove the picture from the corner. Pinning SHALL NOT change the clipboard, any file, or which app is active.

#### Scenario: Pinned from the corner
- **WHEN** the user clicks Pin on a capture that was copied
- **THEN** the pin shows the capture above other windows, the clipboard still holds the capture, and the picture leaves the corner

### Requirement: Where a pin stands
A pin SHALL stand at the place on screen where the capture was taken, at its size in points. A capture larger than 80 % of the visible width or height of its screen, or a full-screen capture, SHALL be scaled down to fit half of the visible frame and centred. A pin of the same place as one already there SHALL be moved 24 points down and to the right.

#### Scenario: An area stays where it was
- **WHEN** the user captures an area of 300 × 200 points at the top left of a document and clicks Pin
- **THEN** a window of 300 × 200 points shows the capture over that same place, and the document's app is still active

#### Scenario: A full screen
- **WHEN** the user pins a capture of the full screen
- **THEN** the pin is half the size of the visible frame and centred on that screen

#### Scenario: Pinned twice
- **WHEN** the same area is captured and pinned twice
- **THEN** the second pin stands 24 points lower and to the right of the first

#### Scenario: Its display is gone
- **WHEN** the display a capture was taken on is disconnected before it is pinned
- **THEN** the pin is centred on the main display

### Requirement: Living with a pin
A pin SHALL move when dragged, SHALL grow or shrink around the pointer when scrolled or pinched, between 10 % and 400 % of its size and never beyond the visible frame, and SHALL return to its size with a double-click or ⌘0. While the pointer is on it, a close button SHALL show at its top-left corner. Clicked, it SHALL take the keyboard without making AraUtils the active app: Escape and ⌘W close it, ⌘C copies the capture at full size. Other keys SHALL do nothing.

#### Scenario: Out of the way
- **WHEN** the user scrolls down on a pin
- **THEN** it becomes smaller around the pointer, and the picture is still the whole capture

#### Scenario: Copy from a pin
- **WHEN** the user clicks a pin and presses ⌘C
- **THEN** the capture at its full size is on the clipboard, and the app that was active is still active

#### Scenario: Close with the keyboard
- **WHEN** the user clicks a pin and presses Escape
- **THEN** the pin goes and the keyboard goes back to the app that was active

### Requirement: Pins are never kept
Pins SHALL exist only until they are closed or AraUtils quits. Nothing SHALL be written to disk for a pin.

#### Scenario: Quitting
- **WHEN** AraUtils quits with two pins on screen
- **THEN** both go, and after the next start there are none
