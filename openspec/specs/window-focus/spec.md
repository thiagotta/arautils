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
