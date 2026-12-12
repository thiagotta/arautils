# Spec Delta

## MODIFIED Requirements

### Requirement: Tiles say which desktop a window is on
A tile for a window on another ordinary desktop SHALL show a badge in the shape of a screen with that desktop's number, in the blue of the app icon. Windows on a Space that is showing, and full-screen windows, SHALL NOT have it.

#### Scenario: Another desktop
- **WHEN** the switcher opens on Desktop 1 and lists a window on Desktop 2
- **THEN** its tile shows the badge with a 2, and its tooltip and VoiceOver say "Desktop 2"

#### Scenario: Narrow tile
- **WHEN** the badge does not fit beside the state badge or the window controls
- **THEN** it is left out rather than cut off or overlapping

#### Scenario: One desktop
- **WHEN** the Mac has a single desktop and no full-screen windows
- **THEN** no tile shows a desktop badge
