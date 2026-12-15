# Spec Delta

## ADDED Requirements

### Requirement: Screenshots need Screen Recording only
Capturing SHALL work with Screen Recording alone, whether or not Accessibility is allowed. Without Screen Recording, starting a capture SHALL open the setup window instead of failing silently, and nothing SHALL be frozen. AraUtils SHALL NOT make macOS ask for the permission before the user clicks the button there.

#### Scenario: Not allowed
- **WHEN** Screen Recording is missing and the user presses ⌘⇧2
- **THEN** the setup window comes to the front, and its Screen Recording row says that screenshots need it

#### Scenario: Allowed but not restarted
- **WHEN** Screen Recording was allowed while AraUtils was running and the user presses ⌘⇧2
- **THEN** the setup window shows the Restart button

#### Scenario: Without Accessibility
- **WHEN** Screen Recording is allowed and Accessibility is not
- **THEN** ⌘⇧2 captures an area, while window switching stays off
