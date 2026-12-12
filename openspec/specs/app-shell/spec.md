# app-shell Specification

## Purpose

Defines how arautils is present on the system: a background menu-bar app that hosts its utilities without a Dock icon or main window.

## Requirements

### Requirement: Menu bar presence without a Dock icon
arautils SHALL run as a background app that shows a single menu bar item and SHALL NOT appear in the Dock or in the system app switcher.

#### Scenario: Launch
- **WHEN** the user launches arautils
- **THEN** a menu bar item appears
- **AND** no Dock icon and no main window appear when all required permissions are already granted

### Requirement: Menu bar menu
The menu bar item SHALL open a menu offering Permissions…, About arautils and Quit arautils, in that order, and SHALL show a status line at the top when a required permission is missing.

#### Scenario: Open the menu with everything granted
- **WHEN** the user clicks the menu bar item and all required permissions are granted
- **THEN** the menu shows Permissions…, About arautils and Quit arautils with no status line

#### Scenario: Open the menu with a missing permission
- **WHEN** the user clicks the menu bar item and Accessibility is not granted
- **THEN** the first menu line states that the switcher is off until Accessibility is allowed

### Requirement: Quit releases global shortcuts
When arautils quits it SHALL release every global shortcut it registered so the keys reach other apps again.

#### Scenario: Quit from the menu
- **WHEN** the user chooses Quit arautils
- **THEN** arautils exits
- **AND** pressing ⌥⇥ afterwards is delivered to the frontmost app
