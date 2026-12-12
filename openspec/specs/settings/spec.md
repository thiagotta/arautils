# settings Specification

## Purpose

What can be adjusted in AraUtils, and what each choice does.

## Requirements

### Requirement: Settings window
AraUtils SHALL offer one settings window, with a General tab for what concerns the whole app and one tab per utility. Every change SHALL take effect at once and SHALL survive a restart. A stored value that is missing or invalid SHALL count as the default.

#### Scenario: Categories
- **WHEN** the user opens settings
- **THEN** starting at login is under General, and the shortcut is under Window Switcher

#### Scenario: Change and restart
- **WHEN** the user chooses Large and later restarts AraUtils
- **THEN** the switcher shows large windows

#### Scenario: Damaged preference
- **WHEN** the stored shortcut has no modifier
- **THEN** ⌥⇥ is used

### Requirement: The shortcut can be chosen
The user SHALL be able to choose the shortcut by pressing it. Its modifiers become the keys to hold, and every behaviour described for ⌥ and ⇥ SHALL apply to them instead. The default is ⌥⇥, and one click SHALL restore it.

#### Scenario: New shortcut
- **WHEN** the user records ⌃⇥
- **THEN** ⌃⇥ opens the switcher, releasing ⌃ switches, and ⌥⇥ reaches the app in front

#### Scenario: Recording the current shortcut
- **WHEN** the user presses ⌥⇥ while recording
- **THEN** the switcher does not open and ⌥⇥ is recorded

#### Scenario: Cancel
- **WHEN** the user presses Escape, clicks elsewhere or closes the window while recording
- **THEN** the previous shortcut works again

### Requirement: Shortcuts that cannot work are refused with a reason
A shortcut SHALL be refused, with the reason shown, when it has no ⌘, ⌥ or ⌃, when it includes ⇧, when its key has a job inside the switcher, when macOS uses it or its ⇧ variant, when it is ⌘ and a letter, or when macOS does not accept it. The previous shortcut SHALL stay in use.

#### Scenario: Used by macOS
- **WHEN** the user records ⌘⇥
- **THEN** the window says that macOS already uses it, and recording goes on

#### Scenario: Key with a job
- **WHEN** the user records ⌥W
- **THEN** it is refused

#### Scenario: Everyday shortcut
- **WHEN** the user records ⌘C
- **THEN** it is refused, because most apps need it

### Requirement: Later conflicts with macOS are pointed out
When macOS uses the chosen shortcut, or a key needed inside the switcher with the same modifiers held, the settings window SHALL say so. When macOS uses the shortcut itself, AraUtils SHALL show the settings window at launch.

#### Scenario: Switched on later
- **WHEN** ⌃Space is the shortcut and macOS starts using it to change the keyboard
- **THEN** AraUtils shows the settings window with a warning the next time it starts

### Requirement: Which windows are listed
The user SHALL be able to leave out minimised windows, windows of hidden apps, and windows on other desktops including full-screen ones. The choice SHALL apply when the switcher opens; a window minimised or hidden from the open switcher SHALL keep its place.

#### Scenario: Without minimised windows
- **WHEN** minimised windows are switched off and the switcher opens
- **THEN** no minimised window is listed, whichever desktop it was on

#### Scenario: Minimising from the switcher
- **WHEN** minimised windows are switched off and the user minimises a window from the open switcher
- **THEN** its tile stays until the switcher closes

### Requirement: Size and delay
The user SHALL be able to choose small, medium or large windows in the switcher, which still shrink to fit the screen, and a delay of 0, 0.1, 0.2 or 0.3 seconds before they appear.

#### Scenario: Large with many windows
- **WHEN** Large is chosen and the windows do not fit at that size
- **THEN** they are shown at the largest size that fits

### Requirement: Start at login
The user SHALL be able to have AraUtils start at login. The switch SHALL show the state macOS reports, and when macOS wants approval the window SHALL say where to give it.

#### Scenario: Approval needed
- **WHEN** macOS reports that the login item needs approval
- **THEN** the window says so and offers to open Login Items
