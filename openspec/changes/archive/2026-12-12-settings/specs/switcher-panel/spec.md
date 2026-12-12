# Spec Delta

## MODIFIED Requirements

### Requirement: Empty state
When there are no windows to list, the panel SHALL show the single line "No windows to show" instead of tiles.

#### Scenario: Nothing open
- **WHEN** the switcher is summoned with an empty catalog
- **THEN** the panel shows "No windows to show"

#### Scenario: Everything left out
- **WHEN** windows are open but the settings leave all of them out
- **THEN** the panel shows "No windows to show"
