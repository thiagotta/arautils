## MODIFIED Requirements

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
