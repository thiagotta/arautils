# Spec Delta

## ADDED Requirements

### Requirement: Windows on other Spaces keep their last picture
AraUtils SHALL NOT capture windows on Spaces that are not showing. Their tiles SHALL show the last picture taken, or the app icon when there is none.

#### Scenario: Seen earlier
- **WHEN** a window was pictured in the switcher and the user then moves to another desktop
- **THEN** its tile still shows that picture
