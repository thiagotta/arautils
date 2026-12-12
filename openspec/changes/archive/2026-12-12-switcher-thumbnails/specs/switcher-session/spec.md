# Spec Delta

## ADDED Requirements

### Requirement: Moving the pointer over a tile selects it
While the panel is visible, moving the pointer over a tile SHALL select that tile once the pointer has travelled at least 12 points since the panel appeared. A pointer that is resting where the panel appears, or that only jitters, SHALL NOT change the selection.

#### Scenario: Pointer moves onto a tile
- **WHEN** the panel is visible with B selected and the user moves the pointer onto C
- **THEN** C is selected

#### Scenario: Panel appears under a resting pointer
- **WHEN** the panel appears with B selected and the pointer happens to rest over C without moving
- **THEN** B stays selected

#### Scenario: Accidental nudge
- **WHEN** the panel is visible with B selected and the pointer, resting over C, moves by 3 points
- **THEN** B stays selected

### Requirement: Clicking a tile switches to it
Clicking a tile SHALL end the session and switch to that tile's window, whether or not ⌥ is still held.

#### Scenario: Click
- **WHEN** the panel is visible and the user clicks C
- **THEN** the session ends and C is focused
- **AND** releasing ⌥ afterwards does nothing

### Requirement: Clicking outside cancels
Clicking anywhere outside the panel while it is visible SHALL end the session without switching.

#### Scenario: Click on the desktop
- **WHEN** the panel is visible and the user clicks outside it
- **THEN** the panel closes and the previously focused window keeps focus

### Requirement: Held keys repeat
Holding ⇥ or an arrow key during a session SHALL repeat the step using the delay and rate from the user's keyboard settings, and SHALL stop as soon as the key or ⌥ is released.

#### Scenario: Hold Tab
- **WHEN** the user keeps ⇥ held with ⌥ down for longer than their key-repeat delay
- **THEN** the selection keeps advancing at their key-repeat rate until ⇥ is released

#### Scenario: Release stops immediately
- **WHEN** the user releases ⇥ during a repeat
- **THEN** the selection does not advance again

### Requirement: Arrow keys move between rows
While the panel is visible with more than one row, ⌥↓ and ⌥↑ SHALL move the selection to the horizontally nearest tile in the next or previous row, and SHALL do nothing when there is no such row.

#### Scenario: Down
- **WHEN** the first tile of the first row is selected and the user presses ↓ with ⌥ held
- **THEN** the nearest tile in the second row is selected

#### Scenario: No row below
- **WHEN** a tile in the last row is selected and the user presses ↓ with ⌥ held
- **THEN** the selection does not change
