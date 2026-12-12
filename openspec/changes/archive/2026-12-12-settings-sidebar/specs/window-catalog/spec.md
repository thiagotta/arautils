## MODIFIED Requirements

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

## ADDED Requirements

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
