# window-catalog Specification

## Purpose

Defines which windows the switcher knows about, what state it tracks for each, how the list stays current, and the order in which windows are offered.

## Requirements

### Requirement: Lists user-facing windows of regular apps
The catalog SHALL contain the standard windows and titled dialogs of apps that appear in the Dock, on every Space including full-screen Spaces, and SHALL exclude panels, palettes, system dialogs, windows smaller than 100×50 points, windows that were closed but are still held in memory, and the switcher itself.

#### Scenario: Standard window
- **WHEN** an app with a Dock icon has a standard document window open
- **THEN** the window is in the catalog with its title and app name

#### Scenario: Floating palette
- **WHEN** an app shows a floating tool palette
- **THEN** the palette is not in the catalog

#### Scenario: Untitled dialog
- **WHEN** an app shows a dialog with no title
- **THEN** the dialog is not in the catalog

#### Scenario: Background agent
- **WHEN** an app without a Dock icon opens a window
- **THEN** the window is not in the catalog

#### Scenario: Window on another desktop
- **WHEN** a listed window is on Desktop 1 and the user switches to Desktop 2
- **THEN** the window stays in the catalog, in its place in the order

#### Scenario: Full-screen window
- **WHEN** an app has a full-screen window and the user is on an ordinary desktop
- **THEN** the full-screen window is in the catalog

#### Scenario: Closed on another desktop
- **WHEN** the user closes a window whose app keeps it in memory
- **THEN** the window is not in the catalog

#### Scenario: Window that cannot be described
- **WHEN** a window on another desktop exists but its app gives no description of it, and it was not known before
- **THEN** it is not listed until it can be described

### Requirement: Includes minimised and hidden windows with their state
The catalog SHALL include minimised windows and the windows of hidden apps, and SHALL record for each window whether it is minimised, whether its app is hidden, and whether it is full screen.

#### Scenario: Minimised window
- **WHEN** the user minimises a window
- **THEN** the window stays in the catalog marked as minimised

#### Scenario: Hidden app
- **WHEN** the user hides an app
- **THEN** its windows stay in the catalog marked as hidden

### Requirement: Stays current without being asked
The catalog SHALL reflect windows opening, closing, being retitled, minimised or restored, and apps launching, quitting, hiding or unhiding, without any enumeration at the moment the switcher is summoned.

#### Scenario: Window opens
- **WHEN** an app opens a new window
- **THEN** the window is in the catalog within one second

#### Scenario: Window closes
- **WHEN** the user closes a window
- **THEN** the window leaves the catalog within one second

#### Scenario: App quits
- **WHEN** an app quits
- **THEN** all of its windows leave the catalog

### Requirement: An unanswered query never removes windows
If an app fails to answer a query about its windows, the catalog SHALL keep the windows it already knows for that app and retry later.

#### Scenario: Busy app
- **WHEN** an app is unresponsive while the catalog refreshes it
- **THEN** its previously known windows remain in the catalog

### Requirement: Most-recently-used order
The catalog SHALL order windows by how recently the user focused them, most recent first, and SHALL know whether the first window currently has keyboard focus. Windows the user has not focused since AraUtils started SHALL follow, in front-to-back screen order as seen when first discovered.

#### Scenario: Focus moves a window to the front
- **WHEN** the user focuses window B while the order is A, B, C
- **THEN** the order becomes B, A, C

#### Scenario: Closing the front window
- **WHEN** the order is A, B, C and A closes
- **THEN** the order is B, C

#### Scenario: Never-focused windows
- **WHEN** AraUtils starts with windows X in front of Y on screen and the user has focused neither
- **THEN** X is ordered before Y

#### Scenario: Focus leaves the listed windows
- **WHEN** the user clicks the desktop or activates an app that has no listed window
- **THEN** the order is unchanged and the catalog reports that no listed window has focus

#### Scenario: Activating an app
- **WHEN** the user activates an app by clicking its Dock icon
- **THEN** that app's focused window becomes first in the order

### Requirement: Knows where each window is
The catalog SHALL know, for each window, whether it is on a Space that is currently showing and, if it is on another ordinary desktop, that desktop's number as in Mission Control.

#### Scenario: Switching desktops
- **WHEN** the user switches from Desktop 1 to Desktop 2
- **THEN** windows on Desktop 1 are marked as on Desktop 1, and windows on Desktop 2 carry no mark

#### Scenario: Second display
- **WHEN** a window is on the Space showing on another display
- **THEN** it counts as currently showing

#### Scenario: Window on all desktops
- **WHEN** a window is assigned to all desktops
- **THEN** it counts as currently showing

#### Scenario: Empty desktop
- **WHEN** the user moves to a desktop without windows and opens the switcher
- **THEN** no window counts as having focus, the most recently used one is offered first, and choosing it switches to its desktop

### Requirement: Re-verified when the system changes under it
The catalog SHALL be re-verified when the active Space changes, when displays change, and after the Mac wakes or is unlocked.

#### Scenario: Space changes while the switcher is open
- **WHEN** the active Space changes while the switcher is open
- **THEN** no tile is removed, moved or relabelled until the next time it opens

#### Scenario: Wake
- **WHEN** the Mac wakes and windows were closed or moved meanwhile
- **THEN** the catalog matches the windows that exist within five seconds, without the user doing anything

#### Scenario: macOS does not answer
- **WHEN** macOS gives no answer about which windows are on other Spaces
- **THEN** windows already listed stay, and the question is asked again

### Requirement: AraUtils' own windows are listed
The settings, setup and About windows of AraUtils SHALL be listed like windows of other apps while they are open. The switcher itself SHALL NOT be listed.

#### Scenario: Back to the settings
- **WHEN** the settings are open, the user works in another app and presses ⌥⇥
- **THEN** the settings are listed at their place in the order of use, and choosing them brings them to the front with the keyboard

#### Scenario: Closed from the switcher
- **WHEN** the user presses W on the settings in the open switcher
- **THEN** the settings close and their tile goes

#### Scenario: AraUtils hidden
- **WHEN** AraUtils is hidden and the user presses ⌥⇥
- **THEN** the switcher appears, and choosing the settings shows them again

### Requirement: Knows apps without windows
The catalog SHALL know which running apps that appear in the Dock have no window, the one used last first. An app that did not answer, or answered only in part, SHALL NOT count as one of them.

#### Scenario: Last window closed
- **WHEN** the user closes the only window of Notes and Notes keeps running
- **THEN** Notes is an app without windows

#### Scenario: No answer
- **WHEN** an app hangs while it is asked for its windows for the first time
- **THEN** it is not offered as an app without windows

### Requirement: A window with macOS tabs is one window
Windows that macOS shows as tabs of one window SHALL be listed once, with the title of the tab in front.

#### Scenario: Three tabs
- **WHEN** a Finder window has three tabs
- **THEN** one tile stands for it

#### Scenario: Another tab
- **WHEN** the user changes to another tab of that window
- **THEN** there is still one tile, now with that tab's title

#### Scenario: Minimised
- **WHEN** that window is minimised or its app hidden
- **THEN** there is still one tile
