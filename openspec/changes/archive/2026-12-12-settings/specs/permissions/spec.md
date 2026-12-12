# Spec Delta

## MODIFIED Requirements

### Requirement: Ready means the switcher works
The setup window SHALL say that AraUtils is ready only while the switcher is running. If the shortcut is unavailable, the setup window SHALL open at launch, say so, and offer to try again or choose another shortcut, and the menu SHALL name the reason.

#### Scenario: Shortcut refused
- **WHEN** Accessibility is granted but macOS refuses the shortcut
- **THEN** the heading reads "Window switching is off", the text names the shortcut, and there are Try Again and Change Shortcut… buttons

#### Scenario: Trying again
- **WHEN** the shortcut has become available and the user clicks Try Again
- **THEN** the switcher starts and the heading reads "AraUtils is ready"

### Requirement: Another switcher is pointed out
While another switcher known to use ⌥⇥ by default is running and the shortcut is ⌥⇥, the setup window SHALL say that it normally uses the same shortcut and offer to quit it. AraUtils SHALL NOT quit it without a click.

#### Scenario: Another switcher running
- **WHEN** the setup window is open and such a switcher is running
- **THEN** a row names it with a button to quit it, and the row disappears once it has quit
