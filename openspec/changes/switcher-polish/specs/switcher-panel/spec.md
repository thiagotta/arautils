## ADDED Requirements

### Requirement: Dock badges
The first tile of an app SHALL show on the app icon the badge that the app has in the Dock. Badges SHALL NOT delay the panel: the last known ones are shown at once, and changes are shown when they are known, without moving anything, also while the switcher is open. When the Dock does not answer, the last known badges SHALL stay. VoiceOver SHALL read the badge with the tile.

#### Scenario: Unread mail
- **WHEN** Mail has a badge with a 3 in the Dock and two open windows
- **THEN** the first of its tiles shows a red 3 on the icon, and the second shows none

#### Scenario: Large number
- **WHEN** the badge is 1204
- **THEN** the tile shows "999+"

### Requirement: Tile of an app without windows
An app without windows SHALL be shown with its icon in place of a picture and its name, and VoiceOver SHALL say that it is an app. Its tile SHALL NOT offer to close, minimise or make full screen.

#### Scenario: Pointer
- **WHEN** the pointer is over the tile of an app without windows
- **THEN** it is selected and shows no window buttons
