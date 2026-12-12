# window-catalog Specification

## Purpose

Defines which windows the switcher knows about, what state it tracks for each, how the list stays current, and the order in which windows are offered.

## Requirements

### Requirement: Lists user-facing windows of regular apps
The catalog SHALL contain the standard windows and titled dialogs of apps that appear in the Dock, on the current Space, and SHALL exclude panels, palettes, system dialogs, windows smaller than 100×50 points, and AraUtils' own windows.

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
