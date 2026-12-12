# Spec Delta

## MODIFIED Requirements

### Requirement: The list is fixed for the duration of a session
The windows offered and their order SHALL NOT change while a session is open, except that a window which closes SHALL be removed with the selection moving to the nearest remaining window. Whether a window is minimised, hidden or full screen SHALL be kept current.

#### Scenario: Focus changes elsewhere during a session
- **WHEN** a session is open and another window gains focus in the background
- **THEN** the order shown does not change

#### Scenario: Selected window closes
- **WHEN** a session is open with B selected in A, B, C and B closes
- **THEN** the list becomes A, C with C selected

#### Scenario: State changes during a session
- **WHEN** a listed window is minimised while a session is open
- **THEN** its tile stays in place and shows the minimised badge

### Requirement: Release commits
Releasing ⌥ while a session is open SHALL end the session and switch to the selected window, regardless of which app is frontmost and whether ⇧ is still held. After an action on a window, releasing ⌥ SHALL end the session without switching, until the selection is moved or the action turns out to have had no effect.

#### Scenario: Commit
- **WHEN** B is selected and the user releases ⌥
- **THEN** the session ends and B is focused

#### Scenario: Release goes unnoticed
- **WHEN** the system fails to report the release of ⌥ while a session is open
- **THEN** the session still commits within 100 ms of the physical release

#### Scenario: Release after an action
- **WHEN** the user minimises the selected window from the switcher and releases ⌥
- **THEN** the session ends, the window stays minimised and focus stays where it was

#### Scenario: Slow close
- **WHEN** a window the user closed goes only after the ring was back in the accent colour
- **THEN** the next window is selected, and releasing ⌥ does not switch to it

#### Scenario: Moving on after an action
- **WHEN** the user closes a window, moves the selection to B and releases ⌥
- **THEN** B is focused

### Requirement: Session keys exist only during a session
The shortcuts for Escape, the arrow keys and the window actions SHALL be captured only while a session is open.

#### Scenario: Outside a session
- **WHEN** no session is open and the user presses ⌥← in a text editor
- **THEN** the text editor receives the keystroke

### Requirement: Moving the pointer over a tile selects it
While the panel is visible, moving the pointer over a tile SHALL select that tile once the pointer has travelled at least 12 points since the panel appeared, the keyboard last moved the selection, or a tile last went. A pointer that is resting where the panel appears, or that only jitters, SHALL NOT change the selection.

#### Scenario: Pointer moves onto a tile
- **WHEN** the panel is visible with B selected and the user moves the pointer onto C
- **THEN** C is selected

#### Scenario: Panel appears under a resting pointer
- **WHEN** the panel appears with B selected and the pointer happens to rest over C without moving
- **THEN** B stays selected

#### Scenario: Accidental nudge
- **WHEN** the panel is visible with B selected and the pointer, resting over C, moves by 3 points
- **THEN** B stays selected

#### Scenario: Brushing the trackpad after using the keyboard
- **WHEN** the pointer rests over C, the user selects B with the keyboard, and the pointer moves by 3 points
- **THEN** B stays selected
