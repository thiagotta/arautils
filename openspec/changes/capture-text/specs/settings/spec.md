## MODIFIED Requirements

### Requirement: Capture settings
The settings SHALL have two pages under Screenshots: Shortcuts, with those for an area, for the full screen, for the previous area and for text; and Capture, with a "Selecting" group for the magnifier and adjusting before capturing, what happens to captures, and the folder while they are saved. Each SHALL fit without scrolling. At first the shortcuts are ⌘⇧2, ⌘⇧1, none for the previous area and ⌃⌘⇧2 for text, the magnifier is on, adjusting is off, and captures are copied.

#### Scenario: Saving switched on
- **WHEN** the user chooses "Copied and saved"
- **THEN** the folder appears with a button to choose another, and the next capture is copied and saved

#### Scenario: Adjusting switched on
- **WHEN** the user switches on "Adjust before capturing"
- **THEN** the next selection stays after release until Return

#### Scenario: Screen Recording missing
- **WHEN** Screen Recording is not allowed and the page is open
- **THEN** it says that screenshots are off until it is allowed, with a button that opens the setup window
