# Spec Delta

## ADDED Requirements

### Requirement: Controls on the tile under the pointer
Moving the pointer onto a tile SHALL show close, minimise and full-screen buttons on that tile only. Clicking a button SHALL perform its action without switching. A middle click on a tile SHALL close its window. A click SHALL count only if the button went down and up on the same target. The buttons SHALL disappear when the pointer leaves the tile or the keyboard moves the selection.

#### Scenario: Close by pointer
- **WHEN** the user points at a tile and clicks its close button
- **THEN** the window closes and the switcher stays open

#### Scenario: Resting pointer
- **WHEN** the panel appears under a pointer that does not move
- **THEN** no buttons are shown

### Requirement: A double click spares the next window
After a tile goes, clicks SHALL be ignored for the length of a double click or until the pointer is moved on purpose, and SHALL NOT reach the app behind where the panel was.

#### Scenario: Double click
- **WHEN** the user double-clicks a close button and another tile moves under the pointer
- **THEN** only the first window closes and the switcher stays open

#### Scenario: Double middle click
- **WHEN** the user middle-clicks a tile twice and another tile moves under the pointer
- **THEN** only the first window closes

### Requirement: The selection shows whether release will switch
The selection ring SHALL be in the accent colour when releasing the modifier will switch to the selected window, and grey when it will not.

#### Scenario: After an action
- **WHEN** the user minimises the selected window from the switcher
- **THEN** the ring turns grey, and moving the selection turns it back to the accent colour
