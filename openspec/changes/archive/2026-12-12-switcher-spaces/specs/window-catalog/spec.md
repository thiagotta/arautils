# Spec Delta

## MODIFIED Requirements

### Requirement: Lists user-facing windows of regular apps
The catalog SHALL contain the standard windows and titled dialogs of apps that appear in the Dock, on every Space including full-screen Spaces, and SHALL exclude panels, palettes, system dialogs, windows smaller than 100×50 points, windows that were closed but are still held in memory, and AraUtils' own windows.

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

## ADDED Requirements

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
