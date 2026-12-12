# Spec Delta

## ADDED Requirements

### Requirement: A missing permission is announced
When AraUtils is opened without Accessibility, it SHALL show the setup window in front of other windows on the current Space, with a heading saying that window switching is off.

#### Scenario: Opened without Accessibility
- **WHEN** the user opens AraUtils and Accessibility is not granted
- **THEN** the setup window is the frontmost ordinary window, and its heading reads "Window switching is off"

#### Scenario: Granted while the window is open
- **WHEN** Accessibility is granted while the setup window is open
- **THEN** the heading changes to "AraUtils is ready" and the window names the shortcut

#### Scenario: Revoked while running
- **WHEN** Accessibility is revoked while AraUtils is running
- **THEN** the menu bar icon and menu show that the switcher is off, and no window opens by itself

### Requirement: System prompts stay visible
AraUtils SHALL NOT open System Settings or any window of its own over a permission prompt it has just asked macOS to show.

#### Scenario: First request for Screen Recording
- **WHEN** the user first clicks the Screen Recording button
- **THEN** only the system prompt appears, naming AraUtils

#### Scenario: Later requests
- **WHEN** the user clicks the button again
- **THEN** System Settings opens at the Screen Recording pane

### Requirement: Stale grants are explained
If Accessibility is still not granted after the user has used its button, the row SHALL say how to replace an entry that looks switched on but does not apply.

#### Scenario: Entry from an earlier signature
- **WHEN** System Settings shows AraUtils switched on but macOS does not grant the permission
- **THEN** the row tells the user to remove the entry and allow it again
