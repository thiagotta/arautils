## MODIFIED Requirements

### Requirement: Captures in the menu
The menu SHALL offer Capture Area, Capture Full Screen, Capture Previous Area and Capture Text with their shortcuts, above Settings…, whether or not window switching is on. While there are pinned captures, it SHALL also offer Close All Pins. Capture Previous Area SHALL be dimmed while there is no previous area. A capture started there SHALL NOT contain the menu. A capture shortcut that macOS refused SHALL be named in a status line.

#### Scenario: From the menu
- **WHEN** the user chooses Capture Area
- **THEN** the menu closes, and the screen freezes without it

#### Scenario: Previous area from the menu
- **WHEN** the user has captured an area and chooses Capture Previous Area
- **THEN** the menu closes, and the same area is captured without it

#### Scenario: Shortcut not available
- **WHEN** macOS refuses ⌘⇧2
- **THEN** the menu says "⌘⇧2 is not available", and Capture Area still works

#### Scenario: Text from the menu
- **WHEN** the user chooses Capture Text and selects an area
- **THEN** the menu closes and the text in the area is copied

#### Scenario: Pins from the menu
- **WHEN** two captures are pinned and the user chooses Close All Pins
- **THEN** both pins go, and the item is no longer in the menu
