## ADDED Requirements

### Requirement: Actions on an app without windows
Hide and quit SHALL work on the tile of an app without windows as on any other. Close, minimise and full screen SHALL be refused audibly and change nothing.

#### Scenario: Close
- **WHEN** an app without windows is selected and the user presses W
- **THEN** a beep is heard and the tile stays
