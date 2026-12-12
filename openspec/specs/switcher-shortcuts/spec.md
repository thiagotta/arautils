# switcher-shortcuts Specification

## Purpose

Which shortcuts open the switcher and with which windows, how it takes shortcuts over from macOS and gives them back in every case, and how single apps are exempted.

## Requirements

### Requirement: Shortcuts for fewer windows
Besides the shortcut for all windows there SHALL be one for the windows of the active app and one for the windows on the screen in use. Both SHALL have no shortcut until the user records one, and everything described for ⌥⇥ SHALL apply to them with their own keys.

#### Scenario: Active app
- **WHEN** the windows are A1, B1, A2 with A1 in focus, and the user presses the shortcut for the active app
- **THEN** A1 and A2 are offered with A2 selected

#### Scenario: Not set
- **WHEN** the user has recorded no shortcut for the active app
- **THEN** AraUtils captures no keys for it

#### Scenario: Another shortcut while open
- **WHEN** the switcher is open and the user presses one of the other two shortcuts
- **THEN** the open list and its selection stay as they are

### Requirement: The screen in use
The screen in use SHALL be the one with keyboard focus, where the switcher appears. A window SHALL belong to the screen that holds most of it. When macOS does not say where windows are, all windows SHALL be offered.

#### Scenario: Two screens
- **WHEN** the focused window is on the left screen and the user presses the shortcut for the screen
- **THEN** only windows on the left screen are offered

#### Scenario: One screen
- **WHEN** there is only one screen
- **THEN** the shortcut offers the same windows as the one for all windows

### Requirement: Taking over shortcuts of macOS
When the user chooses ⌘⇥ or the macOS shortcut for the next window of an app, AraUtils SHALL switch that shortcut and its ⇧ variant off in macOS while its own is in use. It SHALL take over only ones that were on, and SHALL refuse the choice when it cannot guarantee giving them back.

#### Scenario: Using ⌘⇥
- **WHEN** ⌘⇥ is the shortcut for all windows and the user presses it
- **THEN** AraUtils opens and the macOS app switcher does not

#### Scenario: Not given to AraUtils
- **WHEN** macOS refuses to register a shortcut that was taken over
- **THEN** that shortcut works as macOS' own again, and the menu and settings say that AraUtils did not get it

#### Scenario: Switched on by something else
- **WHEN** another app switches the macOS app switcher on again while ⌘⇥ is in use
- **THEN** AraUtils takes it over again at the latest when the next app comes to the front

### Requirement: Giving them back
AraUtils SHALL give taken shortcuts back when it quits, when the switcher stops, when another shortcut is chosen, while one is recorded, and in apps where shortcuts are off. If AraUtils ends without warning they SHALL be back within a second. At launch, AraUtils SHALL give back any still marked as taken.

#### Scenario: Force quit
- **WHEN** ⌘⇥ is taken over and the user force quits AraUtils
- **THEN** ⌘⇥ opens the macOS app switcher again within a second

#### Scenario: Permission withdrawn
- **WHEN** ⌘⇥ is taken over and the user withdraws Accessibility
- **THEN** ⌘⇥ opens the macOS app switcher again

### Requirement: Exceptions for apps
For each app, the user SHALL be able to leave its windows out, or to turn all shortcuts off while it is in front. The shortcut for the active app SHALL offer its windows even if they are otherwise left out.

#### Scenario: Windows left out
- **WHEN** the windows of Notes are left out and the user opens all windows
- **THEN** no window of Notes is listed

#### Scenario: Shortcuts off
- **WHEN** shortcuts are off in a remote desktop app and it is in front
- **THEN** ⌥⇥ reaches that app, and works again as soon as another app is in front
- **AND** the menu of the menu bar icon says that shortcuts are off in that app
