# app-shell Specification

## Purpose

Defines how AraUtils is present on the system: a background menu-bar app that hosts its utilities, and is in the Dock only while one of its windows is open.

## Requirements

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

### Requirement: Menu bar menu
The menu bar item SHALL open a menu offering Search Windows…, Capture Area, Capture Full Screen, Settings…, Permissions…, About AraUtils and Quit AraUtils, in that order, and SHALL show a status line at the top when a required permission is missing.

#### Scenario: Open the menu with everything granted
- **WHEN** the user clicks the menu bar item and all required permissions are granted
- **THEN** the menu shows Search Windows…, Capture Area, Capture Full Screen, Settings…, Permissions…, About AraUtils and Quit AraUtils with no status line

#### Scenario: Open the menu with a missing permission
- **WHEN** the user clicks the menu bar item and Accessibility is not granted
- **THEN** the first menu line states that the switcher is off until Accessibility is allowed, and Search Windows… is not offered

### Requirement: Quit releases global shortcuts
When AraUtils quits it SHALL release every global shortcut it registered so the keys reach other apps again.

#### Scenario: Quit from the menu
- **WHEN** the user chooses Quit AraUtils
- **THEN** AraUtils exits
- **AND** pressing ⌥⇥ afterwards is delivered to the frontmost app

### Requirement: The menu bar icon shows whether the switcher is on
The menu bar icon SHALL be a macaw's head in the single colour the menu bar gives its icons. It SHALL be crossed out while the switcher is off and normal while it is on, with a tooltip and VoiceOver description that say the same.

#### Scenario: Off
- **WHEN** the switcher is not running
- **THEN** the icon is crossed out and described as "AraUtils: window switching is off"

#### Scenario: Turned on
- **WHEN** the switcher starts
- **THEN** the icon returns to normal and is described as "AraUtils"

#### Scenario: Light and dark menu bar
- **WHEN** the menu bar changes between light and dark, or the item is highlighted because its menu is open
- **THEN** the icon takes the same colour as the system's own menu bar icons

#### Scenario: Turning on or off moves nothing
- **WHEN** the icon changes between normal and crossed out
- **THEN** the head stays the same size and in the same place, and neighbouring menu bar items do not move

### Requirement: Opening a running copy responds
Opening AraUtils while it is already running SHALL bring its open window to the front. With none open it SHALL show the settings window when window switching is on, and the setup window with the state of each permission when it is off.

#### Scenario: Opened again
- **WHEN** window switching is on, no window of AraUtils is open and the user opens AraUtils from Finder, Spotlight or the command line
- **THEN** the settings window comes to the front

#### Scenario: Opened again with something missing
- **WHEN** window switching is off, no window of AraUtils is open and the user opens AraUtils again
- **THEN** the setup window comes to the front

### Requirement: The menu bar icon can be hidden
The user SHALL be able to hide the menu bar icon. It SHALL still appear while window switching is off. Settings SHALL say how to get back, and SHALL offer Permissions… and Quit itself.

#### Scenario: Hidden
- **WHEN** the icon is hidden and window switching is on
- **THEN** no icon is shown, and opening AraUtils again shows the settings window

#### Scenario: Hidden and not running
- **WHEN** the icon is hidden and the user starts AraUtils, other than by logging in
- **THEN** the settings window appears, because nothing else would show that it started

#### Scenario: Something needs attention
- **WHEN** the icon is hidden and Accessibility is revoked
- **THEN** the crossed-out icon appears

### Requirement: AraUtils has its own app icon
AraUtils SHALL have one app icon, the blue macaw with a gear for an eye, wherever macOS or AraUtils itself shows the app. It SHALL fill the standard icon shape at every size, without a plate or border added by macOS.

#### Scenario: Large
- **WHEN** the setup window or About AraUtils is open
- **THEN** it shows the macaw icon

#### Scenario: Small
- **WHEN** macOS shows the app at 16 or 32 pixels, as in a Finder list
- **THEN** the macaw reaches the edges of the icon shape, with no grey plate around it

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

### Requirement: Captures in the menu
The menu SHALL offer Capture Area, Capture Full Screen, Capture Previous Area and Capture Text with their shortcuts, above Settings…, whether or not window switching is on. While there are pinned captures, it SHALL also offer Close All Pins. Capture Previous Area SHALL be dimmed while there is no previous area. A capture started there SHALL NOT contain the menu. A capture shortcut that macOS refused SHALL be named in a status line.

#### Scenario: From the menu
- **WHEN** the user chooses Capture Area
- **THEN** the menu closes, and the screen freezes without it

#### Scenario: Previous area from the menu
- **WHEN** the user has captured an area and chooses Capture Previous Area
- **THEN** the menu closes, and the same area is captured without it

#### Scenario: Shortcut not available
- **WHEN** macOS refuses ⌘⇧2
- **THEN** the menu says "⌘⇧2 is not available", and Capture Area still works

#### Scenario: Text from the menu
- **WHEN** the user chooses Capture Text and selects an area
- **THEN** the menu closes and the text in the area is copied

#### Scenario: Pins from the menu
- **WHEN** two captures are pinned and the user chooses Close All Pins
- **THEN** both pins go, and the item is no longer in the menu
