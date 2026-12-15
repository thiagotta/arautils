# window-actions Specification

## Purpose

Acting on windows and their apps from the open switcher, without switching to them.

## Requirements

### Requirement: Keys act on the selected window
While the panel is visible, AraUtils SHALL close the selected window with W, minimise or restore it with M, turn full screen on or off with F, hide or show its app with H, and quit its app with Q, the hold modifier being held. The keys SHALL follow the current keyboard layout, SHALL act once per press, SHALL work the same with ⌘ also held, and SHALL NOT reach the app in front.

#### Scenario: Close
- **WHEN** the user presses W with a window selected
- **THEN** that window closes as if its close button had been clicked, and its tile disappears

#### Scenario: Minimise and restore
- **WHEN** the user presses M twice, waiting for the badge in between
- **THEN** the window is minimised, then restored, and focus stays with the app in front

#### Scenario: Held key
- **WHEN** the user keeps W pressed
- **THEN** one window closes

#### Scenario: Impatient second press
- **WHEN** the user presses W twice quickly and the first window has not closed yet
- **THEN** the second press asks nothing more of that window

#### Scenario: ⌘W out of habit
- **WHEN** the user presses ⌘W with ⌥ held
- **THEN** the selected window closes and the app in front keeps its windows

#### Scenario: Before the panel is visible
- **WHEN** the user presses W within the show delay
- **THEN** nothing is closed and the app in front receives no character

#### Scenario: Other layouts
- **WHEN** the keyboard layout is AZERTY
- **THEN** the key that types W closes the window

### Requirement: A quick second press spares the next window
When the selected window goes and another takes the selection, the action keys SHALL be ignored for 0.3 seconds, unless the user moves the selection.

#### Scenario: Second press just after the window went
- **WHEN** the user presses Q twice quickly and the app quits between the presses
- **THEN** only that app quits

### Requirement: Unsaved work is safe
Closing and quitting SHALL use the app's normal path, so that it can ask about unsaved changes. AraUtils SHALL NOT force an app to quit.

#### Scenario: Unsaved document
- **WHEN** the user closes a window with unsaved changes and the app asks what to do
- **THEN** the tile stays, and after one second releasing the modifier switches to that window

#### Scenario: One window of a quitting app asks
- **WHEN** the user quits an app with two windows, one closes and the other asks about changes
- **THEN** after three seconds releasing the modifier switches to the window that asks, if it is selected

### Requirement: Impossible actions are refused audibly
If a window or app does not support an action, AraUtils SHALL play the system alert sound and change nothing. Quitting Finder SHALL be refused.

#### Scenario: No full screen
- **WHEN** the user presses F on a window that cannot be full screen
- **THEN** the alert sounds and the window is unchanged

### Requirement: Unresponsive apps do not block
An app that does not answer SHALL NOT delay the switcher or the next switch.

#### Scenario: Hung app
- **WHEN** the user presses W on a window of a hung app, then moves to another window and releases
- **THEN** the switch happens without waiting

### Requirement: Actions on an app without windows
Hide and quit SHALL work on the tile of an app without windows as on any other. Close, minimise and full screen SHALL be refused audibly and change nothing.

#### Scenario: Close
- **WHEN** an app without windows is selected and the user presses W
- **THEN** a beep is heard and the tile stays
