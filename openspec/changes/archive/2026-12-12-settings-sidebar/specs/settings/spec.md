## MODIFIED Requirements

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
