# Spec Delta

## ADDED Requirements

### Requirement: Windows on other Spaces are reached
Committing to a window on another Space SHALL switch to that Space and focus the chosen window.

#### Scenario: Another desktop
- **WHEN** the user commits to a window on Desktop 2 while on Desktop 1
- **THEN** macOS switches to Desktop 2 and the chosen window receives keyboard input

#### Scenario: Full screen
- **WHEN** the user commits to a full-screen window from an ordinary desktop
- **THEN** macOS switches to its Space and it receives keyboard input

### Requirement: A wrong landing is corrected
After switching to a window on another Space, AraUtils SHALL check that the chosen window has focus and, if another window has it, focus the chosen one again. It SHALL NOT do so once the chosen window has had focus, or once the user has clicked, switched again, gone back, or moved to a third app.

#### Scenario: Another window of the app takes focus
- **WHEN** the Space switch ends with a different window of the same app focused
- **THEN** the chosen window receives focus within 1.5 seconds of the commit

#### Scenario: The user moves on
- **WHEN** the user clicks another window while the Space is still switching
- **THEN** AraUtils leaves focus where the user put it

#### Scenario: The user goes straight back
- **WHEN** the chosen app has come to the front and the user returns to the app they came from within a second
- **THEN** they stay there

#### Scenario: New window after landing
- **WHEN** the chosen window has received focus and the user opens a new window in that app
- **THEN** the new window keeps focus
