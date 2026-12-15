# switcher-search Specification

## Purpose

Finds windows and browser tabs by what they are called, from the open switcher or the menu, and goes to the one chosen.

## Requirements

### Requirement: Starting a search
Pressing S while holding the modifier SHALL turn an open session into a search, also before the panel is visible. "Search Windows…" in the menu SHALL open the switcher searching. From then on releasing the modifier SHALL NOT end the session, and the selection SHALL stay where it was until something is typed.

#### Scenario: From the switcher
- **WHEN** the user holds ⌥, presses ⇥ and S, and lets go of ⌥
- **THEN** the switcher stays open with a search field, showing the same windows and selection

#### Scenario: From the menu
- **WHEN** the user chooses "Search Windows…" in the menu bar menu
- **THEN** the switcher opens with the search field ready for typing

### Requirement: Typing goes to the search field
While searching, all typing SHALL go to the search field and none to the app in front, including with input methods. Letters typed before the modifier is let go SHALL count as plain letters. The app in front SHALL stay active, and SHALL have the keyboard back when the search ends.

#### Scenario: Modifier still held
- **WHEN** the user types "git" while still holding ⌥ after S
- **THEN** the field says "git"

#### Scenario: Cancelled
- **WHEN** the user cancels a search started from a text editor
- **THEN** typing goes to the text editor again, at the same place

### Requirement: What matches
A window SHALL match when every word typed is found in its title or app name; a tab when every word is found in its title or address. Case, accents, "https://" and "www." SHALL NOT matter. The initials of successive words SHALL match too. Only windows the session would list are searched, and tabs only of such windows, private ones included.

#### Scenario: Several words
- **WHEN** the user types "mail inbox"
- **THEN** the Mail window titled "Inbox — 3 unread" is found

#### Scenario: Address
- **WHEN** a tab titled "Pull requests" is at https://github.com/pulls and the user types "github"
- **THEN** the tab is found

#### Scenario: Pasted address
- **WHEN** the user pastes the whole address of a tab, with or without a slash at the end
- **THEN** the tab is found

#### Scenario: Excepted browser
- **WHEN** the windows of a browser are left out in the settings
- **THEN** its tabs are not found

### Requirement: Best match first
Windows SHALL be listed before tabs, each ordered by how well they match: start of the text, start of a word, inside a word; titles before other text; recent windows first among equals. The best match overall SHALL be selected whenever the text changes, a window winning a tie. What matched in the titles and addresses shown SHALL be highlighted and in view; a window found by its app alone SHALL show the app's name. With no text, all windows SHALL be shown in their usual order and no tabs.

#### Scenario: Better tab
- **WHEN** the text is the start of a tab's title and only inside a word of a window's title
- **THEN** the window is listed first and the tab is selected

#### Scenario: Nothing found
- **WHEN** nothing matches
- **THEN** the panel says so and Return does nothing

### Requirement: Choosing a result
Return or a click SHALL end the search and go to the result. ↓, ↑, ⇥ and ⇧⇥ SHALL move the selection; ← and → move in the text. Escape, a click outside or the keyboard going elsewhere SHALL cancel.

#### Scenario: Return
- **WHEN** a window is selected and the user presses Return
- **THEN** that window has the focus

#### Scenario: Input method
- **WHEN** the user clicks a candidate in the window of an input method
- **THEN** it is entered and the search goes on

#### Scenario: Another app comes forward
- **WHEN** another app becomes active while searching
- **THEN** the switcher closes and changes nothing

### Requirement: Going to a tab
Choosing a tab SHALL bring its window to the front and select the tab in it. When the tab has moved, it SHALL be found again by its identity or address. When it is gone, the window SHALL come to the front as it is.

#### Scenario: Background tab
- **WHEN** the user chooses the third tab of a browser window behind others
- **THEN** that window has the focus and shows the third tab

### Requirement: Browser tabs are read only for a search
Tabs SHALL be read when a search starts, without delaying the panel or the typing, and forgotten when it ends. They SHALL NOT be saved, logged or sent anywhere. A browser that does not answer SHALL only be missing from the results. Tabs that arrive late SHALL NOT change the selection.

#### Scenario: Slow browser
- **WHEN** a browser takes a second to answer
- **THEN** windows are found meanwhile, and its tabs are added below without moving the selection

#### Scenario: No search
- **WHEN** the user switches windows without searching
- **THEN** no browser is asked anything

### Requirement: Permission per browser
AraUtils SHALL read a browser's tabs only after the user allowed it in macOS, and SHALL make macOS ask only after a click on "Allow…", and only about the browsers named there. While a running browser has not been decided on, the search SHALL say that its tabs are missing and offer to allow them. After a refusal only the settings SHALL mention it.

#### Scenario: First search
- **WHEN** Safari is running, was never allowed, and the user searches
- **THEN** a line under the results says that Safari's tabs are not included, with a button to allow them

#### Scenario: Refused
- **WHEN** the user has refused access to Safari
- **THEN** searching shows no line about it

### Requirement: A search finds apps without windows
A search SHALL also find, by name, running apps without windows that are not left out in the settings, whether or not the switcher lists them. They SHALL be listed after the windows and before the tabs. With no text they SHALL be shown only if the switcher lists them.

#### Scenario: Not listed, but found
- **WHEN** Notes runs without a window, the switcher does not list such apps, and the user searches for "not"
- **THEN** Notes is found

#### Scenario: Last window closed from the switcher
- **WHEN** the user closes the last window of Notes with W, and then searches for "not"
- **THEN** Notes is found

#### Scenario: Equal match
- **WHEN** a window and an app without windows match equally well
- **THEN** the window is selected
