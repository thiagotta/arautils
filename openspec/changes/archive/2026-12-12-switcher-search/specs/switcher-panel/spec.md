# Spec Delta

## ADDED Requirements

### Requirement: The panel while searching
The search field SHALL appear above the windows without moving them. While typing, the panel SHALL keep its top edge, its width and the size of its tiles; only its height follows the results, scrolling when they do not fit. Tabs SHALL be rows with the browser's icon, the title and the address.

#### Scenario: Search starts
- **WHEN** the user presses S
- **THEN** the field appears above the tiles, and every tile stays where it was unless the panel had to grow wider

#### Scenario: Fewer results
- **WHEN** typing leaves two of ten windows
- **THEN** the panel gets lower and its field stays in place

## MODIFIED Requirements

### Requirement: Does not take focus
Showing or hiding the panel SHALL NOT change the frontmost app, the key window, or the menu bar. Only a search gives the panel the keyboard, and the app in front stays the active one even then.

#### Scenario: Summon and cancel while typing
- **WHEN** the user summons the switcher from a text editor and cancels
- **THEN** the text editor is still frontmost with its insertion point where it was

### Requirement: Selection is announced to assistive technology
Because the tiles never have keyboard focus, AraUtils SHALL announce the selected window (app name, title, state, and position in the list) to assistive technology when the panel appears and whenever the selection changes.

#### Scenario: VoiceOver running
- **WHEN** VoiceOver is on and the selection moves to the Notes window "Shopping" at position 2 of 5
- **THEN** VoiceOver speaks the app name, the title and "2 of 5"
