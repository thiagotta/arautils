## RENAMED Requirements
- FROM: `### Requirement: Menu bar presence without a Dock icon`
- TO: `### Requirement: A menu bar app that is in the Dock while a window is open`

## MODIFIED Requirements

### Requirement: A menu bar app that is in the Dock while a window is open
AraUtils SHALL run as a background app that shows a single menu bar item, unless the user hides it. While its settings, setup or About window is open, and only then, it SHALL also appear in the Dock and in the system app switcher. Showing the window switcher or a search SHALL NOT make it appear there.

#### Scenario: Launch
- **WHEN** the user launches AraUtils
- **THEN** a menu bar item appears
- **AND** no Dock icon and no main window appear when all required permissions are already granted

#### Scenario: Settings opened and closed
- **WHEN** the user opens the settings and later closes them with no other window of AraUtils open
- **THEN** the Dock icon appears with the window and goes with it, and AraUtils keeps running

#### Scenario: Behind another app
- **WHEN** the settings are open behind other windows and the user clicks the Dock icon
- **THEN** the settings come to the front, at the page where they were

### Requirement: Opening a running copy responds
Opening AraUtils while it is already running SHALL bring its open window to the front. With none open it SHALL show the settings window when window switching is on, and the setup window with the state of each permission when it is off.

#### Scenario: Opened again
- **WHEN** window switching is on, no window of AraUtils is open and the user opens AraUtils from Finder, Spotlight or the command line
- **THEN** the settings window comes to the front

#### Scenario: Opened again with something missing
- **WHEN** window switching is off, no window of AraUtils is open and the user opens AraUtils again
- **THEN** the setup window comes to the front

## ADDED Requirements

### Requirement: The window comes back after a permission
When the user allows something that a button in a window of AraUtils led to, that window SHALL come back to the front with the new state, if it is still open. For Screen Recording it SHALL stay where it is, because macOS then asks to quit and reopen AraUtils. While nothing has been allowed, no window SHALL come forward by itself.

#### Scenario: Question answered
- **WHEN** the user clicks "Allow…" beside a browser and answers the question of macOS
- **THEN** the settings are in front, and the row shows the answer

#### Scenario: Allowed in System Settings
- **WHEN** the user clicks "Allow…" for Accessibility in the setup window and switches it on in System Settings
- **THEN** the setup window appears above System Settings with the check mark

#### Scenario: Window closed meanwhile
- **WHEN** the user closes the window before allowing it
- **THEN** no window appears
