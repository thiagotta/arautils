# Spec Delta

## MODIFIED Requirements

### Requirement: Shortcuts that cannot work are refused with a reason
A shortcut SHALL be refused, with the reason shown, when it has no ⌘, ⌥ or ⌃, when it includes ⇧, when its key has a job inside the switcher, when another of the shortcuts uses it, when macOS uses it or its ⇧ variant and cannot give it up, when it is ⌘ and a letter, or when macOS does not accept it. The previous shortcut SHALL stay in use.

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

## ADDED Requirements

### Requirement: Further shortcuts and exceptions in settings
The Window Switcher tab SHALL offer the three shortcuts, with a way to remove the two optional ones, and the list of exceptions. For a shortcut taken from macOS it SHALL say what is replaced.

#### Scenario: Replacing the app switcher
- **WHEN** the user records ⌘⇥
- **THEN** the window says that it replaces the macOS app switcher while AraUtils runs

#### Scenario: Removing
- **WHEN** the user removes the shortcut for the active app
- **THEN** its keys reach other apps again at once

#### Scenario: Adding an exception
- **WHEN** the user opens the menu to add an app
- **THEN** the running apps are offered, and any other app can be chosen

### Requirement: Settings say when switching is off
While window switching is off, the Window Switcher tab SHALL say so with the reason, and SHALL NOT claim that a shortcut is taken from macOS or other apps.

#### Scenario: Shortcut not available
- **WHEN** the shortcut for all windows is not available and the user adds one for the active app
- **THEN** the tab says that window switching is off and that another shortcut for all windows is needed
