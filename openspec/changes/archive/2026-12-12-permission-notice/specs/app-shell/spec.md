# Spec Delta

## ADDED Requirements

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
