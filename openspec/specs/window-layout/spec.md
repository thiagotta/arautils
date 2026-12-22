# window-layout Specification

## Purpose

Arranging windows with the keyboard: the layout keys put the window in front, or the one selected in the switcher, on a half, a quarter or the whole of a screen, or on another screen, and back.

## Requirements

### Requirement: Layout keys act on the window in front
While the layout keys are on and Accessibility is granted, AraUtils SHALL take the layout modifiers (⌃⌥ by default) with each arrow key, alone and with ⇧, system-wide. Each press SHALL arrange the focused window of the app in front, SHALL NOT reach that app, and SHALL NOT change which window or app is in front.

#### Scenario: Left half
- **WHEN** a free window is in front and the user presses ⌃⌥←
- **THEN** the window covers the left half of the usable area of its screen and stays in front with the keyboard

#### Scenario: Key not delivered
- **WHEN** a text editor is in front and the user presses ⌃⌥→
- **THEN** the editor receives no key and its text cursor does not move

### Requirement: The usable area
Halves, quarters and fill SHALL be measured in the usable area of the screen: without the menu bar and without the Dock where it sits on that screen. Halves SHALL split it into two equal columns and quarters into two equal rows of those columns, with no gaps.

#### Scenario: Dock at the bottom
- **WHEN** the Dock is shown at the bottom of the screen and the user fills a window with ⌃⌥↑
- **THEN** the window ends at the top of the Dock and begins below the menu bar

### Requirement: Left and right arrows
⌃⌥← and ⌃⌥→ SHALL put a free or filled window on the half of that side. On a half of the same side, the window SHALL travel to the other half of the next screen in that direction; on the half of the other side, it SHALL go back to before. A quarter SHALL move sideways in its row the same way, except that the opposite arrow moves it to the other quarter of its row on the same screen.

#### Scenario: Travel across a shared edge
- **WHEN** screen B is to the right of screen A, a window is on the right half of A, and the user presses ⌃⌥→
- **THEN** the window is on the left half of B

#### Scenario: Back from the other side
- **WHEN** a window was free, the user pressed ⌃⌥← and then presses ⌃⌥→
- **THEN** the window has the size and place it had before the first press

#### Scenario: Wrapping around
- **WHEN** a window is on the left half of the leftmost screen and the user presses ⌃⌥←
- **THEN** it is on the right half of the rightmost screen

#### Scenario: One screen
- **WHEN** there is one screen, a window is on its left half and the user presses ⌃⌥←
- **THEN** the window is on the right half of the same screen

#### Scenario: Quarter sideways
- **WHEN** a window is on the top-left quarter and the user presses ⌃⌥→
- **THEN** it is on the top-right quarter of the same screen

#### Scenario: Quarter travels
- **WHEN** screen A is to the left of screen B, a window is on the top-left quarter of B, and the user presses ⌃⌥←
- **THEN** it is on the top-right quarter of A

### Requirement: Up arrow
⌃⌥↑ SHALL fill the usable area with a free window or a top quarter, SHALL turn a half into the top quarter of its side, and SHALL turn a bottom quarter into the half of its side. On a filled window it SHALL change nothing.

#### Scenario: Fill
- **WHEN** a free window is in front and the user presses ⌃⌥↑
- **THEN** it fills the usable area of its screen

#### Scenario: Top quarter
- **WHEN** a window is on the right half and the user presses ⌃⌥↑
- **THEN** it is on the top-right quarter

### Requirement: Down arrow
⌃⌥↓ SHALL put a filled window back to before, SHALL minimise a free window or a bottom quarter, SHALL turn a half into the bottom quarter of its side, and SHALL turn a top quarter into the half of its side.

#### Scenario: Back from fill
- **WHEN** a window was free, the user filled it with ⌃⌥↑ and then presses ⌃⌥↓
- **THEN** it has the size and place it had before

#### Scenario: Minimise
- **WHEN** a free window is in front and the user presses ⌃⌥↓
- **THEN** the window is minimised

#### Scenario: Bottom quarter
- **WHEN** a window is on the left half and the user presses ⌃⌥↓
- **THEN** it is on the bottom-left quarter

### Requirement: Placement is read from the window
Each press SHALL start from where the window is now. A window that the user moved or resized since its last arrangement SHALL count as free, while a window whose app adjusted the requested size slightly, as terminals do, SHALL keep its placement.

#### Scenario: Moved by hand
- **WHEN** a window was put on the left half, then dragged by the user to the middle of the screen, and the user presses ⌃⌥→
- **THEN** it goes to the right half rather than back to before

#### Scenario: Terminal
- **WHEN** a terminal put on the left half ends a few points short of it and the user presses ⌃⌥↑
- **THEN** it goes to the top-left quarter

### Requirement: Going back to before
AraUtils SHALL remember the size and place a window had before its first arrangement since it was last free, until the window closes or AraUtils quits. Going back SHALL restore that size, at the same relative place on the screen the window is on now, inside the usable area. Without a remembered frame, going back SHALL centre the window at two thirds of the usable area's width and height.

#### Scenario: Back on another screen
- **WHEN** a free window on screen A was put on its left half, traveled to screen B, and the user presses the opposite arrow
- **THEN** it has its earlier size, at its earlier relative place on B

#### Scenario: Nothing remembered
- **WHEN** a window was on the left half before AraUtils started and the user presses ⌃⌥→
- **THEN** it is centred at two thirds of the usable area

### Requirement: Moving to another screen
⌃⌥⇧ with an arrow SHALL move the window to the nearest screen in that direction. A half, quarter or filled window SHALL keep its placement there; a free window SHALL keep its relative place and size, made smaller only if it does not fit. With no screen in that direction, AraUtils SHALL play the alert sound and change nothing.

#### Scenario: Filled window
- **WHEN** a filled window is on screen A, screen B is above it, and the user presses ⌃⌥⇧↑
- **THEN** the window fills B

#### Scenario: Free window
- **WHEN** a free window takes the left third of screen A and the user presses ⌃⌥⇧→
- **THEN** it takes the left third of the screen to the right of A

#### Scenario: No screen there
- **WHEN** there is one screen and the user presses ⌃⌥⇧→
- **THEN** the alert sounds and the window stays

### Requirement: Windows that cannot take the size
A window that cannot be resized SHALL only be moved, aligned to the outer edge of its target and centred in the target on the other axis. A window that stays larger than its target SHALL be aligned the same way. In both cases the window SHALL stay inside the usable area of the target's screen where it fits.

#### Scenario: Fixed size
- **WHEN** a window that cannot be resized is in front and the user presses ⌃⌥←
- **THEN** its left edge is at the left edge of the usable area, it is centred vertically, and its size is unchanged

#### Scenario: Minimum size
- **WHEN** a window whose minimum width is larger than half the screen is put on the right half
- **THEN** its right edge is at the right edge of the usable area and no part of it is on another screen

### Requirement: Impossible arrangements are refused audibly
AraUtils SHALL play the alert sound and change nothing when no window is in front, when the window is in full screen, when it cannot be reached, and in the switcher when the selected window is minimised or the selection is an app without windows.

#### Scenario: Full screen
- **WHEN** a full-screen window is in front and the user presses ⌃⌥←
- **THEN** the alert sounds and the window stays in full screen

#### Scenario: Nothing in front
- **WHEN** Finder is in front with no windows and the user presses ⌃⌥↑
- **THEN** the alert sounds

### Requirement: One press, one step
A held layout key SHALL act once. Presses in quick succession SHALL each act, each starting from where the previous press put the window, even when the app has not finished moving it.

#### Scenario: Held
- **WHEN** the user holds ⌃⌥← for a second
- **THEN** the window takes one step

#### Scenario: Quick presses
- **WHEN** there are three screens side by side, a window is free on the rightmost, and the user presses ⌃⌥← twice quickly
- **THEN** the window ends on the right half of the middle screen

### Requirement: Unresponsive apps do not block layout
Arranging a window of an app that does not answer SHALL NOT delay other layout keys, the switcher or other windows.

#### Scenario: Hung app
- **WHEN** the user presses ⌃⌥← on a window of a hung app and then opens the switcher
- **THEN** the switcher opens without waiting

### Requirement: AraUtils' own windows
The layout keys SHALL arrange AraUtils' own windows, such as Settings, like any other window, without asking AraUtils through Accessibility.

#### Scenario: Settings
- **WHEN** the settings window is in front and the user presses ⌃⌥→
- **THEN** it moves to the right half, keeping its size, since it cannot be resized

### Requirement: Layout keys in the switcher
While the switcher's panel is visible, the layout keys pressed with the switcher's hold modifier still down SHALL arrange the selected window instead of the window in front. The tile SHALL keep its place, and releasing the hold modifier SHALL NOT switch, as after any other action, until the selection moves.

#### Scenario: Arrange from the switcher
- **WHEN** the user holds ⌥, opens the switcher, selects a window and presses ⌃→
- **THEN** that window covers the right half of its screen, the ring is grey, and releasing ⌥ leaves the app in front where it was

#### Scenario: Before the panel is visible
- **WHEN** the user presses ⌃→ within the show delay
- **THEN** the window in front is arranged, as without the switcher

### Requirement: Layout keys need Accessibility
AraUtils SHALL NOT take the layout keys while Accessibility is not granted or the keys are turned off, and SHALL take them as soon as both allow, without a restart.

#### Scenario: Without permission
- **WHEN** Accessibility is not granted and the user presses ⌃⌥←
- **THEN** the key reaches the app in front

#### Scenario: Granted later
- **WHEN** the user grants Accessibility while AraUtils runs and presses ⌃⌥←
- **THEN** the window in front goes to the left half

### Requirement: Layout keys follow the shortcut exceptions
The layout keys SHALL be let go, like AraUtils' other shortcuts, while an app is in front for which the user turned shortcuts off, and while a shortcut is being recorded.

#### Scenario: Remote desktop
- **WHEN** shortcuts are off in a remote desktop app, it is in front, and the user presses ⌃⌥←
- **THEN** the key reaches that app, and the layout keys work again as soon as another app is in front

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
