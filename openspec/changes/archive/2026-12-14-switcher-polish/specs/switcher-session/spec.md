## ADDED Requirements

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
