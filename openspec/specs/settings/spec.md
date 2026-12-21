# settings Specification

## Purpose

What can be adjusted in AraUtils, and what each choice does.

## Requirements

### Requirement: Settings window
AraUtils SHALL offer one settings window with a sidebar: General for what concerns the whole app, then the pages of each utility under its name. The window SHALL keep its size on every page, and with the default settings no page SHALL need scrolling. Every change SHALL take effect at once and SHALL survive a restart. A stored value that is missing or invalid SHALL count as the default.

#### Scenario: Categories
- **WHEN** the user opens settings
- **THEN** starting at login is under General, and the shortcuts, windows, search and exceptions each have a page under Window Switcher

#### Scenario: Another page
- **WHEN** the user goes from one page to another
- **THEN** neither the window nor the sidebar moves or changes size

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

### Requirement: Later conflicts with macOS are pointed out
When macOS uses the chosen shortcut, or a key needed inside the switcher with the same modifiers held, the settings window SHALL say so. When macOS uses the shortcut itself, AraUtils SHALL show the settings window at launch.

#### Scenario: Switched on later
- **WHEN** ⌃Space is the shortcut and macOS starts using it to change the keyboard
- **THEN** AraUtils shows the settings window with a warning the next time it starts

### Requirement: Which windows are listed
The user SHALL be able to leave out minimised windows, windows of hidden apps, and windows on other desktops including full-screen ones, and to add apps without windows, which are left out at first. The choice SHALL apply when the switcher opens; a window minimised or hidden from the open switcher SHALL keep its place.

#### Scenario: Without minimised windows
- **WHEN** minimised windows are switched off and the switcher opens
- **THEN** no minimised window is listed, whichever desktop it was on

#### Scenario: Minimising from the switcher
- **WHEN** minimised windows are switched off and the user minimises a window from the open switcher
- **THEN** its tile stays until the switcher closes

#### Scenario: With apps without windows
- **WHEN** the user switches on "Apps without windows" and opens the switcher
- **THEN** they are at the end of the list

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

### Requirement: Further shortcuts and exceptions in settings
The Shortcuts page SHALL offer the three shortcuts, with a way to remove the two optional ones, and the Exceptions page the list of exceptions. For a shortcut taken from macOS the page SHALL say what is replaced.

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
While window switching is off, every page of the window switcher SHALL say so with the reason, and SHALL NOT claim that a shortcut is taken from macOS or other apps.

#### Scenario: Shortcut not available
- **WHEN** the shortcut for all windows is not available and the user adds one for the active app
- **THEN** the page says that window switching is off and that another shortcut for all windows is needed

#### Scenario: Accessibility missing
- **WHEN** Accessibility is not allowed
- **THEN** every page of the switcher and the General page say so, with a button that opens the setup window

### Requirement: Browser tabs in settings
The Search page SHALL have a switch for finding browser tabs, on at first. While it is on, each installed browser that can be searched SHALL be listed as allowed, not decided, refused or not open, with the step that comes next. While it is off, no browser SHALL be asked anything and the search SHALL NOT mention tabs.

#### Scenario: Allow
- **WHEN** Safari is running and not decided on, and the user clicks "Allow…" beside it
- **THEN** macOS asks whether AraUtils may control Safari, and the row says "Allowed" after a yes

#### Scenario: Refused before
- **WHEN** the user has refused access to Safari
- **THEN** its row says so and offers to open System Settings

### Requirement: Capture settings
The settings SHALL have two pages under Screenshots: Shortcuts, with those for an area, for the full screen, for the previous area and for text; and Capture, with a "Selecting" group for the magnifier and adjusting before capturing, what happens to captures, and the folder while they are saved. Each SHALL fit without scrolling. At first the shortcuts are ⌘⇧2, ⌘⇧1, none for the previous area and ⌃⌘⇧2 for text, the magnifier is on, adjusting is off, and captures are copied.

#### Scenario: Saving switched on
- **WHEN** the user chooses "Copied and saved"
- **THEN** the folder appears with a button to choose another, and the next capture is copied and saved

#### Scenario: Adjusting switched on
- **WHEN** the user switches on "Adjust before capturing"
- **THEN** the next selection stays after release until Return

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
