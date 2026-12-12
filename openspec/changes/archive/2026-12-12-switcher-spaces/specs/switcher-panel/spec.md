# Spec Delta

## ADDED Requirements

### Requirement: Tiles say which desktop a window is on
A tile for a window on another ordinary desktop SHALL show that desktop's name, shortened to its number when the tile is too narrow. Windows on a Space that is showing, and full-screen windows, SHALL NOT show it.

#### Scenario: Another desktop
- **WHEN** the switcher opens on Desktop 1 and lists a window on Desktop 2
- **THEN** its tile shows "Desktop 2", and VoiceOver includes "Desktop 2"

#### Scenario: One desktop
- **WHEN** the Mac has a single desktop and no full-screen windows
- **THEN** no tile shows a desktop label

#### Scenario: Narrow tile
- **WHEN** the label does not fit beside the state badge
- **THEN** the tile shows only the number
