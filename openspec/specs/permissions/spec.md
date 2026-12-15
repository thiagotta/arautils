# permissions Specification

## Purpose

Defines which macOS privacy permissions AraUtils needs, how it explains and requests them, and how it behaves before and after they are granted or revoked.

## Requirements

### Requirement: Accessibility is required for the switcher
The window switcher SHALL be inactive until the Accessibility permission is granted, and AraUtils SHALL NOT register the switcher shortcuts while it is inactive.

#### Scenario: Shortcut without permission
- **WHEN** Accessibility is not granted and the user presses ⌥⇥
- **THEN** the key is delivered to the frontmost app and no switcher appears

### Requirement: Onboarding explains before asking
When a required permission is missing at launch, AraUtils SHALL show an onboarding window that names the permission, explains in plain words what it enables, and offers one button that opens the matching System Settings pane.

#### Scenario: First launch
- **WHEN** AraUtils launches without Accessibility
- **THEN** the onboarding window appears with an Accessibility row marked as not granted and a button to open System Settings

#### Scenario: Open settings
- **WHEN** the user clicks the row's button
- **THEN** System Settings opens at Privacy & Security › Accessibility

### Requirement: Grants take effect without a restart
AraUtils SHALL detect a permission being granted while it is running, update the onboarding window, and activate the dependent features without requiring a relaunch.

#### Scenario: Grant while onboarding is open
- **WHEN** the user enables AraUtils under Accessibility in System Settings
- **THEN** within two seconds the row shows as granted and the switcher shortcuts become active

### Requirement: Revocation degrades safely
If Accessibility is revoked while AraUtils is running, AraUtils SHALL release the switcher shortcuts, close any open switcher, and report the missing permission in its menu.

#### Scenario: Revoke while running
- **WHEN** the user disables AraUtils under Accessibility
- **THEN** ⌥⇥ is delivered to the frontmost app again
- **AND** the menu shows the missing-permission status line

### Requirement: Permissions are reachable later
The menu SHALL offer Permissions…, which opens the onboarding window showing current status at any time.

#### Scenario: Reopen
- **WHEN** the user chooses Permissions… from the menu
- **THEN** the onboarding window opens showing the current state of each permission

### Requirement: Screen Recording is optional
AraUtils SHALL work without Screen Recording, showing app icons in place of thumbnails. The setup window SHALL say in plain words what the permission adds and what happens without it.

#### Scenario: Declined
- **WHEN** the user grants Accessibility but not Screen Recording
- **THEN** the switcher works and tiles show app icons

#### Scenario: Onboarding row
- **WHEN** the setup window is open and Screen Recording is missing
- **THEN** its row says it adds window pictures and that switching works without it, with a button in the same style as the Accessibility button

### Requirement: Screen Recording takes effect at the next start
Because macOS applies Screen Recording to an app when it starts, AraUtils SHALL show that the permission was received and offer to restart, and SHALL capture thumbnails after the restart.

#### Scenario: Granted while running
- **WHEN** the user enables Screen Recording for AraUtils while the setup window is open
- **THEN** within two seconds the row shows a check mark and a Restart button

#### Scenario: Restart
- **WHEN** the user clicks Restart
- **THEN** AraUtils quits and opens again, and thumbnails are captured

### Requirement: One permission identity for every build
Debug and release builds SHALL present the same identity to macOS (bundle identifier, signing certificate and install path), so a permission granted to one build applies to every later build. The build SHALL fail rather than produce an app whose identity differs.

#### Scenario: Switching configuration
- **WHEN** the user has granted Accessibility to a release build and then installs a debug build
- **THEN** the debug build has the permission without asking again

#### Scenario: Certificate unavailable
- **WHEN** the signing certificate is missing or its key cannot be used
- **THEN** the build stops with an explanation and the previously built app is left in place

#### Scenario: Started outside the bundle
- **WHEN** the executable is started directly instead of as the built app
- **THEN** it explains how to start AraUtils and exits without asking for any permission

### Requirement: Permission requests name AraUtils
AraUtils SHALL request permissions only while it is the process macOS holds responsible for itself, so that prompts and grants name AraUtils and never the app that started it.

#### Scenario: Started from another app's shell
- **WHEN** the app's executable is started directly from a shell inside another app
- **THEN** AraUtils starts itself through Launch Services and the first process exits without asking for a permission

#### Scenario: Already running
- **WHEN** the executable is started directly while AraUtils is running
- **THEN** the running copy is kept and no second copy remains

#### Scenario: Responsibility unknown
- **WHEN** macOS does not say which process is responsible
- **THEN** AraUtils starts normally

### Requirement: A missing permission is announced
When AraUtils is opened without Accessibility, it SHALL show the setup window in front of other windows on the current Space, with a heading saying that window switching is off.

#### Scenario: Opened without Accessibility
- **WHEN** the user opens AraUtils and Accessibility is not granted
- **THEN** the setup window is the frontmost ordinary window, and its heading reads "Window switching is off"

#### Scenario: Granted while the window is open
- **WHEN** Accessibility is granted while the setup window is open
- **THEN** the heading changes to "AraUtils is ready" and the window names the shortcut

#### Scenario: Revoked while running
- **WHEN** Accessibility is revoked while AraUtils is running
- **THEN** the menu bar icon and menu show that the switcher is off, and no window opens by itself

### Requirement: System prompts stay visible
AraUtils SHALL NOT open System Settings or any window of its own over a permission prompt it has just asked macOS to show.

#### Scenario: First request for Screen Recording
- **WHEN** the user first clicks the Screen Recording button
- **THEN** only the system prompt appears, naming AraUtils

#### Scenario: Later requests
- **WHEN** the user clicks the button again
- **THEN** System Settings opens at the Screen Recording pane

### Requirement: Asking replaces a stale entry
When the user asks for a missing permission, AraUtils SHALL first clear its own existing entry for it, so that an entry made for an earlier signature cannot block the new request. It SHALL NOT clear a permission that is in effect, or any other app's entry.

#### Scenario: Entry from an earlier signature
- **WHEN** System Settings shows AraUtils switched on but the permission is not in effect, and the user clicks Allow…
- **THEN** the old entry is cleared and the system prompt appears

#### Scenario: Allowed a moment ago
- **WHEN** Screen Recording was allowed while AraUtils was running and the user clicks the button before the row updates
- **THEN** the permission is kept and the row shows the check mark

### Requirement: Ready means the switcher works
The setup window SHALL say that AraUtils is ready only while the switcher is running. If the shortcut is unavailable, the setup window SHALL open at launch, say so, and offer to try again or choose another shortcut, and the menu SHALL name the reason.

#### Scenario: Shortcut refused
- **WHEN** Accessibility is granted but macOS refuses the shortcut
- **THEN** the heading reads "Window switching is off", the text names the shortcut, and there are Try Again and Change Shortcut… buttons

#### Scenario: Trying again
- **WHEN** the shortcut has become available and the user clicks Try Again
- **THEN** the switcher starts and the heading reads "AraUtils is ready"

### Requirement: Another switcher is pointed out
While another switcher known to use ⌥⇥ by default is running and the shortcut is ⌥⇥, the setup window SHALL say that it normally uses the same shortcut and offer to quit it. AraUtils SHALL NOT quit it without a click.

#### Scenario: Another switcher running
- **WHEN** the setup window is open and such a switcher is running
- **THEN** a row names it with a button to quit it, and the row disappears once it has quit

### Requirement: Comes back after a permission restart
When System Settings quits AraUtils to apply a permission, or the user clicks Restart, AraUtils SHALL open again by itself and show the setup window. It SHALL NOT reopen after any other quit.

#### Scenario: Quit & Reopen
- **WHEN** the user chooses Quit & Reopen in System Settings
- **THEN** AraUtils runs again within a few seconds, with the setup window showing the permission as allowed

#### Scenario: Ordinary quit
- **WHEN** the user quits AraUtils from its menu, or logs out
- **THEN** it stays closed

### Requirement: Screenshots need Screen Recording only
Capturing SHALL work with Screen Recording alone, whether or not Accessibility is allowed. Without Screen Recording, starting a capture SHALL open the setup window instead of failing silently, and nothing SHALL be frozen. AraUtils SHALL NOT make macOS ask for the permission before the user clicks the button there.

#### Scenario: Not allowed
- **WHEN** Screen Recording is missing and the user presses ⌘⇧2
- **THEN** the setup window comes to the front, and its Screen Recording row says that screenshots need it

#### Scenario: Allowed but not restarted
- **WHEN** Screen Recording was allowed while AraUtils was running and the user presses ⌘⇧2
- **THEN** the setup window shows the Restart button

#### Scenario: Without Accessibility
- **WHEN** Screen Recording is allowed and Accessibility is not
- **THEN** ⌘⇧2 captures an area, while window switching stays off
