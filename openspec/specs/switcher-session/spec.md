# switcher-session Specification

## Purpose

Defines the keyboard interaction of the window switcher: how a switching session is started, how the selection moves, and how the session ends by committing or cancelling.

## Requirements

### Requirement: Summon with the trigger shortcut
Pressing ⌥⇥ SHALL start a session with the second window in the catalog order selected when the first one has keyboard focus, and with the first window selected otherwise. ⌥⇧⇥ SHALL start a session with the last window selected. The shortcut keystrokes SHALL NOT reach the frontmost app.

#### Scenario: Forward summon
- **WHEN** no session is open, the order is A, B, C and the user presses ⌥⇥
- **THEN** a session starts with B selected

#### Scenario: Backward summon
- **WHEN** no session is open, the order is A, B, C and the user presses ⌥⇧⇥
- **THEN** a session starts with C selected

#### Scenario: Focus is not on a listed window
- **WHEN** the order is A, B, C, keyboard focus is on the desktop or on a window that is not listed, and the user presses ⌥⇥
- **THEN** a session starts with A selected

#### Scenario: Single window
- **WHEN** the catalog holds exactly one window and the user presses ⌥⇥
- **THEN** a session starts with that window selected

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

### Requirement: Cycle while holding
While the session is open, each ⌥⇥ SHALL move the selection forward by one and each ⌥⇧⇥ backward by one, wrapping at both ends. ⌥→ and ⌥← SHALL do the same, with or without ⇧ held.

#### Scenario: Step forward
- **WHEN** B is selected in A, B, C and the user presses ⇥ while still holding ⌥
- **THEN** C is selected

#### Scenario: Wrap forward
- **WHEN** C is selected in A, B, C and the user presses ⇥ while still holding ⌥
- **THEN** A is selected

#### Scenario: Step backward with shift
- **WHEN** B is selected in A, B, C and the user presses ⇧⇥ while still holding ⌥
- **THEN** A is selected

#### Scenario: Arrow keys
- **WHEN** B is selected in A, B, C and the user presses → while still holding ⌥
- **THEN** C is selected

### Requirement: Release commits
Unless a search has started, releasing ⌥ while a session is open SHALL end the session and switch to the selected window, regardless of which app is frontmost and whether ⇧ is still held. After an action on a window, releasing ⌥ SHALL end the session without switching, until the selection is moved or the action turns out to have had no effect.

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

### Requirement: Escape cancels
Pressing Escape while a session is open SHALL end the session without changing the focused window, and the Escape keystroke SHALL NOT reach the frontmost app.

#### Scenario: Cancel
- **WHEN** B is selected and the user presses Escape while holding ⌥
- **THEN** the session ends and the previously focused window keeps focus
- **AND** releasing ⌥ afterwards does nothing

### Requirement: Quick tap switches without showing the panel
The panel SHALL appear 100 ms after the trigger key press. If ⌥ is released before then, the session SHALL commit without the panel ever appearing.

#### Scenario: Quick tap
- **WHEN** the order is A, B and the user presses and releases ⌥⇥ within 100 ms
- **THEN** B is focused and no panel is shown

#### Scenario: Hold
- **WHEN** the user presses ⌥⇥ and keeps holding ⌥ for longer than 100 ms
- **THEN** the panel appears showing the current selection

### Requirement: Summoning with nothing to switch to
When the catalog is empty, summoning SHALL show the panel's empty state while ⌥ is held, and releasing SHALL end the session without changing focus.

#### Scenario: No windows
- **WHEN** no windows are open and the user presses and holds ⌥⇥
- **THEN** the panel shows that there are no windows
- **AND** releasing ⌥ closes it and changes nothing

### Requirement: Session keys exist only during a session
The shortcuts for Escape, the arrow keys, the window actions and S SHALL be captured only while a session is open and no search has started.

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

### Requirement: Shift alone steps back
While the panel is visible, pressing ⇧ SHALL move the selection backward by one at once. A ⇥ pressed within 0.3 seconds after it SHALL count as part of the same step. ⇧ SHALL do nothing on its own before the panel is visible, and SHALL NOT repeat while held. ⇧ pressed while a layout modifier that the switcher's shortcut does not include is down SHALL NOT step back, since it then belongs to a layout key.

#### Scenario: Shift alone
- **WHEN** C is selected in A, B, C and the user presses ⇧ while holding ⌥
- **THEN** B is selected

#### Scenario: Shift and Tab as one
- **WHEN** C is selected in A, B, C and the user presses ⇧⇥ in one go
- **THEN** B is selected

#### Scenario: Further Tabs
- **WHEN** D is selected in A, B, C, D and the user presses ⇧⇥ and then ⇥ again with ⇧ held
- **THEN** B is selected

#### Scenario: Shift held from opening backwards
- **WHEN** the user opens the switcher with ⌥⇧⇥ and keeps ⇧ held
- **THEN** the last window is selected and stays selected

#### Scenario: Shift as part of a layout key
- **WHEN** C is selected in A, B, C, the layout modifiers are ⌃⌥, and the user holding ⌥ presses ⌃, then ⇧, then →
- **THEN** C stays selected and its window moves to the screen on the right

### Requirement: Apps without windows can be chosen
Where apps without windows are offered they SHALL follow the windows. Choosing one SHALL do what a click on its Dock icon does. Its tile SHALL stay until the app ends or the session does. Shortcuts for the active app or for one screen SHALL NOT offer them.

#### Scenario: Choosing
- **WHEN** the user chooses Notes, which runs without a window
- **THEN** Notes comes to the front and opens its window

#### Scenario: It quits
- **WHEN** the app ends while the switcher is open
- **THEN** its tile goes and the others close up

### Requirement: Dragging through the switcher
The switcher SHALL open and work while the user is dragging something. Pointing anywhere on a tile SHALL select it, and letting go of the modifier SHALL bring that window forward while the drag goes on. Escape SHALL close the switcher and cancel the drag. After the switcher has brought another window forward, Escape SHALL cancel the drag until it ends, and bring back the window it came from, as macOS does.

#### Scenario: A file into another window
- **WHEN** the user drags a file from the Finder, presses ⌥⇥, points at a Mail window and lets go of ⌥
- **THEN** the Mail window is in front and the file can be dropped in it

#### Scenario: Escape
- **WHEN** the user drags a file from the Finder, presses ⌥⇥, and presses Escape with ⌥ still held
- **THEN** the switcher closes and the drag is cancelled, although the Escape was the switcher's

#### Scenario: Escape in the other window
- **WHEN** the user drags a file from the Finder, lets go of ⌥ over a Mail window, and presses Escape there
- **THEN** the drag is cancelled and the Finder window is in front again

### Requirement: Dropping files on a tile
Files dropped on a tile SHALL be opened in its app, and the switcher SHALL close, if the app declares that it opens files with such names. Otherwise the pointer SHALL show that nothing would happen, and a drop SHALL change nothing. Nothing SHALL be moved or copied, and files SHALL NOT be looked into while they are over the switcher.

#### Scenario: Picture on Preview
- **WHEN** the user drops a picture on a tile of Preview
- **THEN** Preview opens it

#### Scenario: App that cannot
- **WHEN** the user drops a picture on a tile of Calculator
- **THEN** nothing is opened and the switcher stays
