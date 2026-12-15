## ADDED Requirements

### Requirement: Knows apps without windows
The catalog SHALL know which running apps that appear in the Dock have no window, the one used last first. An app that did not answer, or answered only in part, SHALL NOT count as one of them.

#### Scenario: Last window closed
- **WHEN** the user closes the only window of Notes and Notes keeps running
- **THEN** Notes is an app without windows

#### Scenario: No answer
- **WHEN** an app hangs while it is asked for its windows for the first time
- **THEN** it is not offered as an app without windows

### Requirement: A window with macOS tabs is one window
Windows that macOS shows as tabs of one window SHALL be listed once, with the title of the tab in front.

#### Scenario: Three tabs
- **WHEN** a Finder window has three tabs
- **THEN** one tile stands for it

#### Scenario: Another tab
- **WHEN** the user changes to another tab of that window
- **THEN** there is still one tile, now with that tab's title

#### Scenario: Minimised
- **WHEN** that window is minimised or its app hidden
- **THEN** there is still one tile
