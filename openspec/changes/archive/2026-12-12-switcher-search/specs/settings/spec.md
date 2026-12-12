# Spec Delta

## ADDED Requirements

### Requirement: Browser tabs in settings
The Window Switcher tab SHALL have a switch for finding browser tabs, on at first. While it is on, each installed browser that can be searched SHALL be listed as allowed, not decided, refused or not open, with the step that comes next. While it is off, no browser SHALL be asked anything and the search SHALL NOT mention tabs.

#### Scenario: Allow
- **WHEN** Safari is running and not decided on, and the user clicks "Allow…" beside it
- **THEN** macOS asks whether AraUtils may control Safari, and the row says "Allowed" after a yes

#### Scenario: Refused before
- **WHEN** the user has refused access to Safari
- **THEN** its row says so and offers to open System Settings
