## ADDED Requirements

### Requirement: A search finds apps without windows
A search SHALL also find, by name, running apps without windows that are not left out in the settings, whether or not the switcher lists them. They SHALL be listed after the windows and before the tabs. With no text they SHALL be shown only if the switcher lists them.

#### Scenario: Not listed, but found
- **WHEN** Notes runs without a window, the switcher does not list such apps, and the user searches for "not"
- **THEN** Notes is found

#### Scenario: Last window closed from the switcher
- **WHEN** the user closes the last window of Notes with W, and then searches for "not"
- **THEN** Notes is found

#### Scenario: Equal match
- **WHEN** a window and an app without windows match equally well
- **THEN** the window is selected
