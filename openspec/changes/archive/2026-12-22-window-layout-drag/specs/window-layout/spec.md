## ADDED Requirements

### Requirement: Drop zones while dragging
While drop zones are on, the layout keys are active and Accessibility is granted, dragging a window with ⇧ held SHALL show a preview of where it will go, chosen on the screen under the pointer: a corner (the outer fifth across and down) for that quarter, the left or right fifth for that half, the top fifth for the whole usable area, and nothing elsewhere.

#### Scenario: Preview
- **WHEN** the user drags a window with ⇧ held to the left fifth of a screen
- **THEN** a preview covers the left half of that screen's usable area

### Requirement: Dropping on a zone
Letting go of the button while a preview shows SHALL arrange the window there as the layout keys would, and the layout keys' way back to before SHALL bring back the frame it had before the drag.

#### Scenario: Right half at a shared edge
- **WHEN** screen B is to the right of screen A and the user drags a window with ⇧ held to the right edge of A and lets go
- **THEN** the window covers the right half of A's usable area

#### Scenario: Quarter
- **WHEN** the user drags a window with ⇧ held into the top-left corner of a screen and lets go
- **THEN** the window covers the top-left quarter

#### Scenario: Back to before
- **WHEN** the user dropped a free window on the left half and presses ⌃⌥→
- **THEN** the window has the frame it had before the drag

### Requirement: Dragging without zones
Without ⇧, or after ⇧ was let go before the button, a drag SHALL be left to macOS and show no preview. A ⇧-drag that does not move a window, such as selecting text, SHALL show nothing.

#### Scenario: ⇧ released first
- **WHEN** the user lets go of ⇧ while the preview shows and then lets go of the button
- **THEN** the preview is gone and the window stays where it was dropped

#### Scenario: Selecting text
- **WHEN** the user ⇧-drags inside a text document
- **THEN** no preview appears and the text is selected as usual

### Requirement: Drop zones setting
The Window Layout page SHALL have a switch "Show drop zones when ⇧ is held while dragging a window", on by default; off, dragging SHALL show no zones.

#### Scenario: Off
- **WHEN** the user turns the switch off and ⇧-drags a window to a screen's edge
- **THEN** no preview appears and the window stays where it is dropped
