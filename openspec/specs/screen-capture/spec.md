# screen-capture Specification

## Purpose

Defines how the user takes a picture of the screen: starting a capture, choosing an area or a window on a screen that stands still, capturing a whole display, and backing out.

## Requirements

### Requirement: Capture an area
The capture shortcut or Capture Area in the menu SHALL freeze every display and let the user drag over an area. Releasing the button SHALL capture that area without a further step. The size in points SHALL be shown while dragging.

#### Scenario: Drag
- **WHEN** the user presses ⌘⇧2, drags over an area of 640 × 400 points and releases
- **THEN** "640 × 400" is shown while the button is down, and that area is captured on release

#### Scenario: Quick hand
- **WHEN** the user presses the mouse button right after ⌘⇧2, before the screen is dimmed
- **THEN** the selection begins where the button went down, and the app below receives no click

#### Scenario: Any direction
- **WHEN** the user drags up and to the left
- **THEN** the area between start and end is captured, the same as in the other direction

#### Scenario: Click without dragging
- **WHEN** the user clicks, or releases with a side shorter than 4 points
- **THEN** nothing is captured and an area can still be chosen

#### Scenario: Past the edge of a display
- **WHEN** the user drags from one display onto another
- **THEN** the selection ends at the edge of the display it began on

### Requirement: The screen stands still while choosing
While the user chooses, every display SHALL show the picture taken when the shortcut was pressed, dimmed outside the selection. An area SHALL be cut from that picture, so the result is what was visible.

#### Scenario: Moving content
- **WHEN** a video is playing and the user takes three seconds to select an area
- **THEN** the capture shows the video as it was when the shortcut was pressed

#### Scenario: Nothing of AraUtils in the capture
- **WHEN** an area is captured
- **THEN** it contains neither the dimming, the edge of the selection nor an earlier confirmation

### Requirement: Capture a window
While choosing, Space SHALL switch between areas and windows. In window mode the frontmost window under the pointer SHALL be highlighted, and a click SHALL capture that window alone, without its shadow and without what covers it.

#### Scenario: Covered window
- **WHEN** the user presses Space and clicks the visible part of a window that another one partly covers
- **THEN** the capture shows the whole clicked window and nothing of the other

#### Scenario: Window closed meanwhile
- **WHEN** the clicked window no longer exists
- **THEN** its area is captured from the frozen picture

#### Scenario: No window there
- **WHEN** the user clicks where there is only the desktop
- **THEN** nothing is captured and a window can still be chosen

#### Scenario: Back to an area
- **WHEN** the user presses Space again
- **THEN** dragging selects an area

### Requirement: Capture the full screen
The full-screen shortcut or Capture Full Screen in the menu SHALL capture the whole display the pointer is on at once, with nothing to choose.

#### Scenario: Two displays
- **WHEN** the pointer is on the second display and the user presses ⌘⇧1
- **THEN** the second display is captured, and the first is not

### Requirement: Cancelling
Escape and a right-click SHALL end a drag that is under way, and otherwise the capture. Cancelling SHALL leave the clipboard and the capture folder unchanged.

#### Scenario: Escape while dragging
- **WHEN** the user presses Escape while dragging
- **THEN** the selection disappears and another area can be chosen

#### Scenario: Escape while choosing
- **WHEN** the user presses Escape without a drag under way
- **THEN** the live screen is back, and the clipboard has what it had before

### Requirement: A capture never gets stuck
Choosing SHALL end without a capture when the displays or the current Space change, when the Mac sleeps or locks, when AraUtils loses the keyboard, or when the window switcher opens. Pressing a capture shortcut again SHALL do nothing meanwhile.

#### Scenario: Display unplugged
- **WHEN** a display is disconnected while the user is choosing
- **THEN** the live screen is back on the others

#### Scenario: Window switcher
- **WHEN** the user presses ⌥⇥ while choosing
- **THEN** the capture ends and the switcher opens

#### Scenario: Pressed twice
- **WHEN** the user presses ⌘⇧2 twice
- **THEN** one capture is under way, as after pressing once

### Requirement: The app in front stays in front
Capturing SHALL NOT activate AraUtils or change which app is active. Keys pressed while choosing SHALL NOT reach any app.

#### Scenario: Paste at once
- **WHEN** the user is writing in an app, captures an area and presses ⌘V
- **THEN** the picture is pasted where they were writing

#### Scenario: Typing while choosing
- **WHEN** the user presses a letter key while choosing
- **THEN** no app receives it and choosing goes on
