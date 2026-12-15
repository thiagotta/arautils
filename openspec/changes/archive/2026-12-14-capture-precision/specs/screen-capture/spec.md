## ADDED Requirements

### Requirement: Magnifier
While an area is being chosen or drawn, a magnifier beside the pointer SHALL show the frozen pixels around it, one display pixel at 8 points, without smoothing, with a grid and the pixel under the pointer framed. It SHALL never cover the pointer, SHALL NOT be in the capture, and SHALL be off while choosing a window, while adjusting without a button down, and when switched off in the settings.

#### Scenario: Aiming
- **WHEN** the user presses ⌘⇧2 and moves the pointer over a button's edge
- **THEN** the magnifier shows the pixels of that edge enlarged, with the one under the pointer framed

#### Scenario: Near the edge of a display
- **WHEN** the pointer is in the lower right corner of a display
- **THEN** the magnifier is above and to the left of it, whole on that display

#### Scenario: Switched off
- **WHEN** the magnifier is switched off in the settings
- **THEN** choosing an area looks as it did without this change

### Requirement: Shaping the selection while dragging
While dragging, holding Space SHALL move the selection with the pointer instead of resizing it, holding ⇧ SHALL make it square, and holding ⌥ SHALL make the start its centre. Letting go of the key SHALL return to the usual drag. The selection SHALL stay on its display.

#### Scenario: Moving with Space
- **WHEN** the user drags a 200 × 100 selection, holds Space and moves 50 points right, then lets go of Space and moves on
- **THEN** the selection is 200 × 100 and 50 points further right, and then resizes from its new place

#### Scenario: Square
- **WHEN** the user drags 300 × 120 points while holding ⇧
- **THEN** the selection is 300 × 300, or as large a square as fits on the display

#### Scenario: From the centre
- **WHEN** the user presses at a point, holds ⌥ and drags 100 points right and 50 down
- **THEN** the selection is 200 × 100 with the pressed point in its middle

### Requirement: Selecting by keyboard
While choosing or drawing an area, the arrow keys SHALL move the pointer by one display pixel, ten with ⇧. Return SHALL begin a selection at the pointer and, when it was begun by Return, end it as a release would. While choosing a window, Return SHALL capture the window under the pointer.

#### Scenario: Keys only
- **WHEN** the user presses ⌘⇧2, moves with the arrow keys, presses Return, moves with the arrow keys and presses Return
- **THEN** the area between the two places is captured, to the pixel

#### Scenario: One pixel
- **WHEN** the user presses → once on a display at 2×
- **THEN** the pointer moves by half a point, and the magnifier by one pixel

#### Scenario: A window by keyboard
- **WHEN** the user presses Space and then Return over a window
- **THEN** that window is captured

### Requirement: Adjusting before capturing
When "Adjust before capturing" is on, releasing a selection SHALL keep it on the frozen screen with handles, to be moved and resized by pointer and keys, and Return, Enter or a double-click inside SHALL capture it. A side SHALL never become shorter than 4 points. The setting is off at first, so that releasing captures.

#### Scenario: Correcting by a pixel
- **WHEN** adjusting is on, the user releases a selection and presses ← and then ⌥→
- **THEN** the selection moves one pixel left and becomes one pixel wider, and nothing is captured until Return

#### Scenario: Resizing by a handle
- **WHEN** the user drags the lower right handle 20 points down
- **THEN** the selection becomes 20 points taller, and its size and the magnifier follow

#### Scenario: Starting again
- **WHEN** the user drags outside the selection
- **THEN** that selection is gone and a new one is drawn

#### Scenario: Off
- **WHEN** adjusting is off and the user releases a selection
- **THEN** it is captured at once, as before

### Requirement: Capturing the previous area
Capture Previous Area in the menu, and its shortcut when one is set, SHALL capture the area last captured, however it was chosen, on the same display, at once and without an overlay. The area SHALL be remembered across restarts. When its display is gone, the same place on the display under the pointer SHALL be used if it fits there; otherwise a problem SHALL be reported and nothing captured.

#### Scenario: Again
- **WHEN** the user has captured an area and chooses Capture Previous Area after the screen changed
- **THEN** the same pixels of the screen are captured as it is now

#### Scenario: Nothing yet
- **WHEN** no area has been captured yet
- **THEN** the menu item is dimmed and its shortcut beeps

#### Scenario: Smaller display
- **WHEN** the display's resolution was lowered since and the area reaches past its edge
- **THEN** the part of the area that is on the display is captured

#### Scenario: Display gone
- **WHEN** the area was on a display that is no longer connected and does not fit on the one under the pointer
- **THEN** the corner says "The previous area was on a display that is not connected."

## MODIFIED Requirements

### Requirement: Cancelling
Escape and a right-click SHALL end a drag that is under way, or the adjusting of a selection, and otherwise the capture. Cancelling SHALL leave the clipboard and the capture folder unchanged.

#### Scenario: Escape while dragging
- **WHEN** the user presses Escape while dragging
- **THEN** the selection disappears and another area can be chosen

#### Scenario: Escape while adjusting
- **WHEN** the user presses Escape while adjusting a selection
- **THEN** the selection disappears and another area can be chosen

#### Scenario: Escape while choosing
- **WHEN** the user presses Escape without a drag under way
- **THEN** the live screen is back, and the clipboard has what it had before
