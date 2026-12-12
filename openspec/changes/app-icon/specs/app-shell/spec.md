# Spec Delta

## MODIFIED Requirements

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

## ADDED Requirements

### Requirement: AraUtils has its own app icon
AraUtils SHALL have one app icon, the blue macaw with a gear for an eye, wherever macOS or AraUtils itself shows the app. It SHALL fill the standard icon shape at every size, without a plate or border added by macOS.

#### Scenario: Large
- **WHEN** the setup window or About AraUtils is open
- **THEN** it shows the macaw icon

#### Scenario: Small
- **WHEN** macOS shows the app at 16 or 32 pixels, as in a Finder list
- **THEN** the macaw reaches the edges of the icon shape, with no grey plate around it
