# Spec Delta

## MODIFIED Requirements

### Requirement: Shift alone steps back
While the panel is visible, pressing ⇧ SHALL move the selection backward by one at once. A ⇥ pressed within 0.3 seconds after it SHALL count as part of the same step. ⇧ SHALL do nothing on its own before the panel is visible, and SHALL NOT repeat while held. ⇧ pressed while a layout modifier that the switcher's shortcut does not include is down SHALL NOT step back, since it then belongs to a layout key.

#### Scenario: Shift alone
- **WHEN** C is selected in A, B, C and the user presses ⇧ while holding ⌥
- **THEN** B is selected

#### Scenario: Shift and Tab as one
- **WHEN** C is selected in A, B, C and the user presses ⇧⇥ in one go
- **THEN** B is selected

#### Scenario: Further Tabs
- **WHEN** D is selected in A, B, C, D and the user presses ⇧⇥ and then ⇥ again with ⇧ held
- **THEN** B is selected

#### Scenario: Shift held from opening backwards
- **WHEN** the user opens the switcher with ⌥⇧⇥ and keeps ⇧ held
- **THEN** the last window is selected and stays selected

#### Scenario: Shift as part of a layout key
- **WHEN** C is selected in A, B, C, the layout modifiers are ⌃⌥, and the user holding ⌥ presses ⌃, then ⇧, then →
- **THEN** C stays selected and its window moves to the screen on the right
