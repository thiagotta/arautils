# Spec Delta

## ADDED Requirements

### Requirement: The menu bar icon can be hidden
The user SHALL be able to hide the menu bar icon. It SHALL still appear while window switching is off. Settings SHALL say how to get back, and SHALL offer Permissions… and Quit itself.

#### Scenario: Hidden
- **WHEN** the icon is hidden and window switching is on
- **THEN** no icon is shown, and opening AraUtils again shows the settings window

#### Scenario: Hidden and not running
- **WHEN** the icon is hidden and the user starts AraUtils, other than by logging in
- **THEN** the settings window appears, because nothing else would show that it started

#### Scenario: Something needs attention
- **WHEN** the icon is hidden and Accessibility is revoked
- **THEN** the crossed-out icon appears

## MODIFIED Requirements

### Requirement: Menu bar presence without a Dock icon
AraUtils SHALL run as a background app that shows a single menu bar item, unless the user hides it, and SHALL NOT appear in the Dock or in the system app switcher.

#### Scenario: Launch
- **WHEN** the user launches AraUtils
- **THEN** a menu bar item appears
- **AND** no Dock icon and no main window appear when all required permissions are already granted

### Requirement: Menu bar menu
The menu bar item SHALL open a menu offering Settings…, Permissions…, About AraUtils and Quit AraUtils, in that order, and SHALL show a status line at the top when a required permission is missing.

#### Scenario: Open the menu with everything granted
- **WHEN** the user clicks the menu bar item and all required permissions are granted
- **THEN** the menu shows Settings…, Permissions…, About AraUtils and Quit AraUtils with no status line

#### Scenario: Open the menu with a missing permission
- **WHEN** the user clicks the menu bar item and Accessibility is not granted
- **THEN** the first menu line states that the switcher is off until Accessibility is allowed

### Requirement: Opening a running copy responds
Opening AraUtils while it is already running SHALL show the settings window when window switching is on, and the setup window with the state of each permission when it is off.

#### Scenario: Opened again
- **WHEN** window switching is on and the user opens AraUtils from Finder, Spotlight or the command line
- **THEN** the settings window comes to the front

#### Scenario: Opened again with something missing
- **WHEN** window switching is off and the user opens AraUtils again
- **THEN** the setup window comes to the front
