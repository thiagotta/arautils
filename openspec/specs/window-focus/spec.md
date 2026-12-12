# window-focus Specification

## Purpose

Defines what happens to the chosen window when a switch is committed, so that the window the user picked reliably ends up frontmost and ready for input.

## Requirements

### Requirement: The chosen window becomes frontmost and key
Committing a switch SHALL make the chosen window's app frontmost and the chosen window its key window, raised above that app's other windows, without raising the app's other windows above windows of other apps.

#### Scenario: Window of another app
- **WHEN** the user commits to a window of an app that is not frontmost
- **THEN** that app becomes frontmost and the chosen window receives keyboard input

#### Scenario: Another window of the same app
- **WHEN** the user commits to a different window of the frontmost app
- **THEN** that window becomes the key window

#### Scenario: Only the chosen window is raised
- **WHEN** the user commits to one window of an app that has three
- **THEN** the app's other two windows keep their place behind windows of other apps

### Requirement: Minimised windows are restored
Committing to a minimised window SHALL restore it from the Dock and focus it.

#### Scenario: Minimised
- **WHEN** the user commits to a minimised window
- **THEN** the window is restored and receives keyboard input

### Requirement: Hidden apps are shown
Committing to a window of a hidden app SHALL unhide the app and focus the chosen window.

#### Scenario: Hidden app
- **WHEN** the user commits to a window of a hidden app
- **THEN** the app is shown and the chosen window receives keyboard input

### Requirement: Committing to the current window changes nothing
Committing to the window that already has focus SHALL leave focus and window order unchanged.

#### Scenario: Same window
- **WHEN** the catalog holds one window, it has focus, and the user commits to it
- **THEN** nothing visibly changes

### Requirement: An unresponsive app is still brought forward
If the chosen window's app does not answer, AraUtils SHALL still bring the app and window to the front and SHALL NOT block further switching.

#### Scenario: Hung app
- **WHEN** the user commits to a window of an unresponsive app
- **THEN** the app comes to the front
- **AND** the switcher can be summoned again immediately

### Requirement: Windows on other Spaces are reached
Committing to a window on another Space SHALL switch to that Space and focus the chosen window.

#### Scenario: Another desktop
- **WHEN** the user commits to a window on Desktop 2 while on Desktop 1
- **THEN** macOS switches to Desktop 2 and the chosen window receives keyboard input

#### Scenario: Full screen
- **WHEN** the user commits to a full-screen window from an ordinary desktop
- **THEN** macOS switches to its Space and it receives keyboard input

### Requirement: A wrong landing is corrected
After switching to a window on another Space, AraUtils SHALL check that the chosen window has focus and, if another window has it, focus the chosen one again. It SHALL NOT do so once the chosen window has had focus, or once the user has clicked, switched again, gone back, or moved to a third app.

#### Scenario: Another window of the app takes focus
- **WHEN** the Space switch ends with a different window of the same app focused
- **THEN** the chosen window receives focus within 1.5 seconds of the commit

#### Scenario: The user moves on
- **WHEN** the user clicks another window while the Space is still switching
- **THEN** AraUtils leaves focus where the user put it

#### Scenario: The user goes straight back
- **WHEN** the chosen app has come to the front and the user returns to the app they came from within a second
- **THEN** they stay there

#### Scenario: New window after landing
- **WHEN** the chosen window has received focus and the user opens a new window in that app
- **THEN** the new window keeps focus
