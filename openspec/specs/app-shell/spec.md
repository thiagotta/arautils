# app-shell Specification

## Purpose

Defines how AraUtils is present on the system: a background menu-bar app that hosts its utilities without a Dock icon or main window.

## Requirements

### Requirement: Menu bar presence without a Dock icon
AraUtils SHALL run as a background app that shows a single menu bar item and SHALL NOT appear in the Dock or in the system app switcher.

#### Scenario: Launch
- **WHEN** the user launches AraUtils
- **THEN** a menu bar item appears
- **AND** no Dock icon and no main window appear when all required permissions are already granted

### Requirement: Menu bar menu
The menu bar item SHALL open a menu offering Permissions…, About AraUtils and Quit AraUtils, in that order, and SHALL show a status line at the top when a required permission is missing.

#### Scenario: Open the menu with everything granted
- **WHEN** the user clicks the menu bar item and all required permissions are granted
- **THEN** the menu shows Permissions…, About AraUtils and Quit AraUtils with no status line

#### Scenario: Open the menu with a missing permission
- **WHEN** the user clicks the menu bar item and Accessibility is not granted
- **THEN** the first menu line states that the switcher is off until Accessibility is allowed

### Requirement: Quit releases global shortcuts
When AraUtils quits it SHALL release every global shortcut it registered so the keys reach other apps again.

#### Scenario: Quit from the menu
- **WHEN** the user chooses Quit AraUtils
- **THEN** AraUtils exits
- **AND** pressing ⌥⇥ afterwards is delivered to the frontmost app

### Requirement: The menu bar icon shows whether the switcher is on
The menu bar icon SHALL be crossed out while the switcher is off and normal while it is on, with a tooltip and VoiceOver description that say the same.

#### Scenario: Off
- **WHEN** the switcher is not running
- **THEN** the icon is crossed out and described as "AraUtils: window switching is off"

#### Scenario: Turned on
- **WHEN** the switcher starts
- **THEN** the icon returns to normal

### Requirement: Opening a running copy responds
Opening AraUtils while it is already running SHALL show the setup window with the current state of each permission.

#### Scenario: Opened again
- **WHEN** AraUtils is running and the user opens it from Finder, Spotlight or the command line
- **THEN** the setup window comes to the front
