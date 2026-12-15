# switcher-panel Specification

## Purpose

Defines what the window switcher shows on screen: where the panel appears, what each tile contains, how selection and window state are displayed, and how the panel coexists with the app the user is working in.

## Requirements

### Requirement: Appears centred on the active screen above everything
The panel SHALL appear centred in the visible area of the screen that has keyboard focus, above all other windows including full-screen apps.

#### Scenario: Two displays
- **WHEN** the focused window is on the secondary display and the user summons the switcher
- **THEN** the panel appears centred on the secondary display

#### Scenario: Full-screen app
- **WHEN** the frontmost app is in full screen and the user summons the switcher
- **THEN** the panel appears over the full-screen app

### Requirement: Does not take focus
Showing or hiding the panel SHALL NOT change the frontmost app, the key window, or the menu bar. Only a search gives the panel the keyboard, and the app in front stays the active one even then.

#### Scenario: Summon and cancel while typing
- **WHEN** the user summons the switcher from a text editor and cancels
- **THEN** the text editor is still frontmost with its insertion point where it was

### Requirement: One tile per window
The panel SHALL show one tile per window in session order, each with the app's icon and a label. The label SHALL be the window title, or the app name when the title is empty, on a single line truncated with an ellipsis.

#### Scenario: Titled window
- **WHEN** a window titled "Quarterly report" of Pages is listed
- **THEN** its tile shows the Pages icon and "Quarterly report"

#### Scenario: Untitled window
- **WHEN** a listed window has an empty title
- **THEN** its tile label is the app name

#### Scenario: Long title
- **WHEN** a title is wider than its tile
- **THEN** it is shown on one line ending in an ellipsis and the tile keeps its size

### Requirement: Selection is unmistakable
Exactly one tile SHALL be shown as selected, using the user's accent colour as both a fill and a ring, and the selected tile SHALL be fully visible at all times.

#### Scenario: Selection moves
- **WHEN** the selection changes
- **THEN** the previous tile loses the selected treatment and the new tile gains it in the same frame

#### Scenario: Selection off-view
- **WHEN** the selection moves to a tile outside the visible part of a scrolling panel
- **THEN** the panel scrolls so that tile is fully visible

### Requirement: Window state is visible
A tile SHALL show a badge when its window is minimised, when its app is hidden, or when it is full screen.

#### Scenario: Minimised window
- **WHEN** a minimised window is listed
- **THEN** its tile shows the minimised badge

### Requirement: Sizes to content within the screen
The panel SHALL size itself to its tiles, arranged in centred rows, up to 90% of the visible screen width and 80% of its height. When tiles do not fit at the largest tile size, the panel SHALL use the largest of its smaller tile sizes that fits, and SHALL scroll vertically only when the smallest does not fit.

#### Scenario: Few windows
- **WHEN** three windows are listed
- **THEN** the panel is a single row just wide enough for three tiles

#### Scenario: Many windows
- **WHEN** more windows are listed than fit in one row
- **THEN** tiles wrap into additional centred rows

#### Scenario: Overflow
- **WHEN** the tiles do not fit at any tile size
- **THEN** the panel stays within its maximum size and scrolls vertically

### Requirement: Empty state
When there are no windows to list, the panel SHALL show the single line "No windows to show" instead of tiles.

#### Scenario: Nothing open
- **WHEN** the switcher is summoned with an empty catalog
- **THEN** the panel shows "No windows to show"

#### Scenario: Everything left out
- **WHEN** windows are open but the settings leave all of them out
- **THEN** the panel shows "No windows to show"

### Requirement: Respects accessibility display settings
The panel SHALL use an opaque background when Reduce Transparency is on and a thicker selection ring when Increase Contrast is on, and SHALL follow the light or dark appearance.

#### Scenario: Reduce Transparency
- **WHEN** Reduce Transparency is enabled and the switcher is summoned
- **THEN** the panel background is opaque

### Requirement: Selection is announced to assistive technology
Because the tiles never have keyboard focus, AraUtils SHALL announce the selected window (app name, title, state, and position in the list) to assistive technology when the panel appears and whenever the selection changes.

#### Scenario: VoiceOver running
- **WHEN** VoiceOver is on and the selection moves to the Notes window "Shopping" at position 2 of 5
- **THEN** VoiceOver speaks the app name, the title and "2 of 5"

### Requirement: No animation on the hot path
The panel SHALL appear, change selection and disappear without animation.

#### Scenario: Summon
- **WHEN** the show delay elapses
- **THEN** the panel is fully visible in a single frame

### Requirement: Tiles show a thumbnail when one is available
With thumbnails enabled, a tile SHALL show its window's thumbnail, scaled to fit the slot without distortion, with the app's icon over the bottom-left corner of the slot and the title beside the icon. The icon SHALL be large enough to recognise the app at a glance. With thumbnails off, the icon SHALL be in the middle of the slot and the title below it.

#### Scenario: Thumbnail available
- **WHEN** a thumbnail exists for a listed window
- **THEN** its tile shows the thumbnail, undistorted, with the app icon over its corner and the title beside the icon

#### Scenario: No thumbnail
- **WHEN** thumbnails are enabled and none exists for a listed window
- **THEN** its tile shows a placeholder in the slot, with the icon and title where they are on other tiles

#### Scenario: Thumbnails off
- **WHEN** Screen Recording is not allowed
- **THEN** each tile shows its app icon once, in the middle

### Requirement: Tiles take the shape of their window
When thumbnails are enabled, a tile's width SHALL follow its window's aspect ratio, limited to between 1.2 and 2.2 times the slot height, and SHALL NOT change while the panel is visible.

#### Scenario: Wide and tall windows
- **WHEN** an ultra-wide window and a tall narrow window are listed
- **THEN** the wide window's tile is wider than the tall window's, and both stay within the limits

#### Scenario: Capture arrives
- **WHEN** a thumbnail arrives for a tile that was showing a placeholder
- **THEN** the tile keeps its frame, and its icon and title stay where they are

### Requirement: Tiles say which desktop a window is on
A tile for a window on another ordinary desktop SHALL show a badge in the shape of a screen with that desktop's number, in the blue of the app icon. Windows on a Space that is showing, and full-screen windows, SHALL NOT have it.

#### Scenario: Another desktop
- **WHEN** the switcher opens on Desktop 1 and lists a window on Desktop 2
- **THEN** its tile shows the badge with a 2, and its tooltip and VoiceOver say "Desktop 2"

#### Scenario: Narrow tile
- **WHEN** the badge does not fit beside the state badge or the window controls
- **THEN** it is left out rather than cut off or overlapping

#### Scenario: One desktop
- **WHEN** the Mac has a single desktop and no full-screen windows
- **THEN** no tile shows a desktop badge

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

### Requirement: The panel while searching
The search field SHALL appear above the windows without moving them. While typing, the panel SHALL keep its top edge, its width and the size of its tiles; only its height follows the results, scrolling when they do not fit. Tabs SHALL be rows with the browser's icon, the title and the address.

#### Scenario: Search starts
- **WHEN** the user presses S
- **THEN** the field appears above the tiles, and every tile stays where it was unless the panel had to grow wider

#### Scenario: Fewer results
- **WHEN** typing leaves two of ten windows
- **THEN** the panel gets lower and its field stays in place

### Requirement: Dock badges
The first tile of an app SHALL show on the app icon the badge that the app has in the Dock. Badges SHALL NOT delay the panel: the last known ones are shown at once, and changes are shown when they are known, without moving anything, also while the switcher is open. When the Dock does not answer, the last known badges SHALL stay. VoiceOver SHALL read the badge with the tile.

#### Scenario: Unread mail
- **WHEN** Mail has a badge with a 3 in the Dock and two open windows
- **THEN** the first of its tiles shows a red 3 on the icon, and the second shows none

#### Scenario: Large number
- **WHEN** the badge is 1204
- **THEN** the tile shows "999+"

### Requirement: Tile of an app without windows
An app without windows SHALL be shown with its icon in place of a picture and its name, and VoiceOver SHALL say that it is an app. Its tile SHALL NOT offer to close, minimise or make full screen.

#### Scenario: Pointer
- **WHEN** the pointer is over the tile of an app without windows
- **THEN** it is selected and shows no window buttons
