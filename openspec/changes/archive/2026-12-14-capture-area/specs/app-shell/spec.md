# Spec Delta

## ADDED Requirements

### Requirement: Captures in the menu
The menu SHALL offer Capture Area and Capture Full Screen with their shortcuts, above Settings…, whether or not window switching is on. A capture started there SHALL NOT contain the menu. A capture shortcut that macOS refused SHALL be named in a status line.

#### Scenario: From the menu
- **WHEN** the user chooses Capture Area
- **THEN** the menu closes, and the screen freezes without it

#### Scenario: Shortcut not available
- **WHEN** macOS refuses ⌘⇧2
- **THEN** the menu says "⌘⇧2 is not available", and Capture Area still works

## MODIFIED Requirements

### Requirement: Menu bar menu
The menu bar item SHALL open a menu offering Search Windows…, Capture Area, Capture Full Screen, Settings…, Permissions…, About AraUtils and Quit AraUtils, in that order, and SHALL show a status line at the top when a required permission is missing.

#### Scenario: Open the menu with everything granted
- **WHEN** the user clicks the menu bar item and all required permissions are granted
- **THEN** the menu shows Search Windows…, Capture Area, Capture Full Screen, Settings…, Permissions…, About AraUtils and Quit AraUtils with no status line

#### Scenario: Open the menu with a missing permission
- **WHEN** the user clicks the menu bar item and Accessibility is not granted
- **THEN** the first menu line states that the switcher is off until Accessibility is allowed, and Search Windows… is not offered
