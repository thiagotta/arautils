# Spec Delta

## ADDED Requirements

### Requirement: Capture settings
The settings SHALL have a page for capturing under Screenshots, with the shortcuts for an area and for the full screen, what happens to captures, and the folder while they are saved. At first the shortcuts are ⌘⇧2 and ⌘⇧1 and captures are copied.

#### Scenario: Saving switched on
- **WHEN** the user chooses "Copied and saved"
- **THEN** the folder appears with a button to choose another, and the next capture is copied and saved

#### Scenario: Screen Recording missing
- **WHEN** Screen Recording is not allowed and the page is open
- **THEN** it says that screenshots are off until it is allowed, with a button that opens the setup window

### Requirement: Capture shortcuts can be chosen
The user SHALL be able to record, remove and restore each capture shortcut. ⇧ SHALL be allowed. A shortcut SHALL be refused, with the reason shown and the previous one kept, when it has no ⌘, ⌥ or ⌃, when it is ⌘ and a letter without another modifier, or when macOS or another shortcut of AraUtils uses it.

#### Scenario: Used by macOS
- **WHEN** the user records ⌘⇧4 while macOS uses it for its own screenshots
- **THEN** it is refused, and the page says where to switch it off

#### Scenario: Switched off in macOS
- **WHEN** the user has switched off ⌘⇧4 in System Settings and records it
- **THEN** it captures an area

#### Scenario: Used by the switcher
- **WHEN** ⌥⇥ opens the window switcher and the user records it for capturing
- **THEN** it is refused, naming what it already does

#### Scenario: Removed
- **WHEN** the user removes the shortcut for the full screen
- **THEN** its keys reach other apps again at once, and the menu still offers the capture

## MODIFIED Requirements

### Requirement: Shortcuts that cannot work are refused with a reason
A shortcut for the window switcher SHALL be refused, with the reason shown, when it has no ⌘, ⌥ or ⌃, when it includes ⇧, when its key has a job inside the switcher, when another shortcut of AraUtils uses it, when macOS uses it or its ⇧ variant and cannot give it up, when it is ⌘ and a letter, or when macOS does not accept it. The previous shortcut SHALL stay in use.

#### Scenario: Used by macOS
- **WHEN** the user records ⌘Space while it opens Spotlight
- **THEN** the window says that macOS already uses it, and recording goes on

#### Scenario: Key with a job
- **WHEN** the user records ⌥W
- **THEN** it is refused

#### Scenario: Everyday shortcut
- **WHEN** the user records ⌘C
- **THEN** it is refused, because most apps need it

#### Scenario: Already in use
- **WHEN** ⌥⇥ opens all windows and the user records it for the active app
- **THEN** it is refused, naming what it already does
