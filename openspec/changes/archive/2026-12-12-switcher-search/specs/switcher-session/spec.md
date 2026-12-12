# Spec Delta

## MODIFIED Requirements

### Requirement: Release commits
Unless a search has started, releasing ⌥ while a session is open SHALL end the session and switch to the selected window, regardless of which app is frontmost and whether ⇧ is still held. After an action on a window, releasing ⌥ SHALL end the session without switching, until the selection is moved or the action turns out to have had no effect.

#### Scenario: Commit
- **WHEN** B is selected and the user releases ⌥
- **THEN** the session ends and B is focused

#### Scenario: Release goes unnoticed
- **WHEN** the system fails to report the release of ⌥ while a session is open
- **THEN** the session still commits within 100 ms of the physical release

#### Scenario: Release after an action
- **WHEN** the user minimises the selected window from the switcher and releases ⌥
- **THEN** the session ends, the window stays minimised and focus stays where it was

#### Scenario: Slow close
- **WHEN** a window the user closed goes only after the ring was back in the accent colour
- **THEN** the next window is selected, and releasing ⌥ does not switch to it

#### Scenario: Moving on after an action
- **WHEN** the user closes a window, moves the selection to B and releases ⌥
- **THEN** B is focused

### Requirement: Session keys exist only during a session
The shortcuts for Escape, the arrow keys, the window actions and S SHALL be captured only while a session is open and no search has started.

#### Scenario: Outside a session
- **WHEN** no session is open and the user presses ⌥← in a text editor
- **THEN** the text editor receives the keystroke
