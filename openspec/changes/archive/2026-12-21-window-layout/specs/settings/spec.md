# Spec Delta

## ADDED Requirements

### Requirement: Window layout page
Settings SHALL have a Window Layout utility with a Keyboard page. It SHALL show the layout modifiers in a field, and a legend of what each arrow does, written with the chosen modifiers. When the layout keys are off, the legend SHALL give way to a line saying so.

#### Scenario: Default
- **WHEN** the user opens Window Layout › Keyboard for the first time
- **THEN** the field shows ⌃⌥ Arrows and the legend names ⌃⌥ ← →, ⌃⌥ ↑, ⌃⌥ ↓ and ⌃⌥⇧ Arrows

#### Scenario: Off
- **WHEN** the user removes the layout keys
- **THEN** the page says that arranging windows with the keyboard is off, and ⌃⌥← reaches the app in front

#### Scenario: Without Accessibility
- **WHEN** Accessibility is not granted and the user opens the Keyboard page
- **THEN** the page says that the keys work once AraUtils may use Accessibility, with a button that shows the permissions

### Requirement: The layout modifiers can be chosen
The user SHALL choose the layout modifiers by holding them and pressing any arrow key. They SHALL apply at once to all eight layout keys. One click SHALL go back to ⌃⌥, another SHALL turn the keys off. The choice SHALL survive a restart.

#### Scenario: New modifiers
- **WHEN** the user records ⌃⌘→
- **THEN** ⌃⌘ with the arrows arranges windows, ⌃⌘⇧ with the arrows moves them between screens, and ⌃⌥← reaches the app in front

#### Scenario: Cancel
- **WHEN** the user presses Escape while recording
- **THEN** the previous modifiers stay in use

### Requirement: Layout modifiers that cannot work are refused with a reason
Layout modifiers SHALL be refused, with the reason shown, when they have fewer than two of ⌘, ⌥ and ⌃, when they include ⇧, when they equal or are contained in the modifiers of a switcher shortcut, when another shortcut of AraUtils uses them with an arrow, or when macOS uses them with an arrow and cannot give it up. The previous modifiers SHALL stay in use.

#### Scenario: One modifier
- **WHEN** the user records ⌥←
- **THEN** it is refused, because arrows with ⌥ alone move the text cursor

#### Scenario: Switcher's modifier
- **WHEN** the switcher opens with ⌃⌥⇥ and the user records ⌃⌥←
- **THEN** it is refused, because the switcher uses ⌃⌥ with arrows to move between rows

### Requirement: Keys held by other apps are pointed out
When AraUtils cannot take some of the layout keys because another app holds them, the Keyboard page SHALL name those keys as a warning, and the other layout keys SHALL keep working.

#### Scenario: Another window manager
- **WHEN** another app already holds ⌃⌥← and ⌃⌥→
- **THEN** the page warns that another app uses ⌃⌥← and ⌃⌥→, and ⌃⌥↑ fills the window in front

## MODIFIED Requirements

### Requirement: Shortcuts that cannot work are refused with a reason
A shortcut for the window switcher SHALL be refused, with the reason shown, when it has no ⌘, ⌥ or ⌃, when it includes ⇧, when its key has a job inside the switcher, when another shortcut of AraUtils uses it, when its modifiers include all the layout modifiers, when macOS uses it or its ⇧ variant and cannot give it up, when it is ⌘ and a letter, or when macOS does not accept it. The previous shortcut SHALL stay in use.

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

#### Scenario: Layout modifiers
- **WHEN** the layout modifiers are ⌃⌥ and the user records ⌃⌥⇥ for the switcher
- **THEN** it is refused, because ⌃⌥ with the arrows arranges windows
