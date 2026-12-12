# app-shell Specification

## Purpose

Defines how AraUtils is present on the system: a background menu-bar app that hosts its utilities without a Dock icon or main window.

## Requirements

### Requirement: Menu bar presence without a Dock icon
AraUtils SHALL run as a background app that shows a single menu bar item, unless the user hides it, and SHALL NOT appear in the Dock or in the system app switcher.

#### Scenario: Launch
- **WHEN** the user launches AraUtils
- **THEN** a menu bar item appears
- **AND** no Dock icon and no main window appear when all required permissions are already granted

### Requirement: Menu bar menu
The menu bar item SHALL open a menu offering Search Windows…, Settings…, Permissions…, About AraUtils and Quit AraUtils, in that order, and SHALL show a status line at the top when a required permission is missing.

#### Scenario: Open the menu with everything granted
- **WHEN** the user clicks the menu bar item and all required permissions are granted
- **THEN** the menu shows Search Windows…, Settings…, Permissions…, About AraUtils and Quit AraUtils with no status line

#### Scenario: Open the menu with a missing permission
- **WHEN** the user clicks the menu bar item and Accessibility is not granted
- **THEN** the first menu line states that the switcher is off until Accessibility is allowed, and Search Windows… is not offered

### Requirement: Quit releases global shortcuts
When AraUtils quits it SHALL release every global shortcut it registered so the keys reach other apps again.

#### Scenario: Quit from the menu
- **WHEN** the user chooses Quit AraUtils
- **THEN** AraUtils exits
- **AND** pressing ⌥⇥ afterwards is delivered to the frontmost app

### Requirement: The menu bar icon shows whether the switcher is on
The menu bar icon SHALL be a macaw's head in the single colour the menu bar gives its icons. It SHALL be crossed out while the switcher is off and normal while it is on, with a tooltip and VoiceOver description that say the same.

#### Scenario: Off
- **WHEN** the switcher is not running
- **THEN** the icon is crossed out and described as "AraUtils: window switching is off"

#### Scenario: Turned on
- **WHEN** the switcher starts
- **THEN** the icon returns to normal and is described as "AraUtils"

#### Scenario: Light and dark menu bar
- **WHEN** the menu bar changes between light and dark, or the item is highlighted because its menu is open
- **THEN** the icon takes the same colour as the system's own menu bar icons

#### Scenario: Turning on or off moves nothing
- **WHEN** the icon changes between normal and crossed out
- **THEN** the head stays the same size and in the same place, and neighbouring menu bar items do not move

### Requirement: Opening a running copy responds
Opening AraUtils while it is already running SHALL show the settings window when window switching is on, and the setup window with the state of each permission when it is off.

#### Scenario: Opened again
- **WHEN** window switching is on and the user opens AraUtils from Finder, Spotlight or the command line
- **THEN** the settings window comes to the front

#### Scenario: Opened again with something missing
- **WHEN** window switching is off and the user opens AraUtils again
- **THEN** the setup window comes to the front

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

### Requirement: AraUtils has its own app icon
AraUtils SHALL have one app icon, the blue macaw with a gear for an eye, wherever macOS or AraUtils itself shows the app. It SHALL fill the standard icon shape at every size, without a plate or border added by macOS.

#### Scenario: Large
- **WHEN** the setup window or About AraUtils is open
- **THEN** it shows the macaw icon

#### Scenario: Small
- **WHEN** macOS shows the app at 16 or 32 pixels, as in a Finder list
- **THEN** the macaw reaches the edges of the icon shape, with no grey plate around it
