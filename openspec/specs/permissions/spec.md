# permissions Specification

## Purpose

Defines which macOS privacy permissions arautils needs, how it explains and requests them, and how it behaves before and after they are granted or revoked.

## Requirements

### Requirement: Accessibility is required for the switcher
The window switcher SHALL be inactive until the Accessibility permission is granted, and arautils SHALL NOT register the switcher shortcuts while it is inactive.

#### Scenario: Shortcut without permission
- **WHEN** Accessibility is not granted and the user presses ⌥⇥
- **THEN** the key is delivered to the frontmost app and no switcher appears

### Requirement: Onboarding explains before asking
When a required permission is missing at launch, arautils SHALL show an onboarding window that names the permission, explains in plain words what it enables, and offers one button that opens the matching System Settings pane.

#### Scenario: First launch
- **WHEN** arautils launches without Accessibility
- **THEN** the onboarding window appears with an Accessibility row marked as not granted and a button to open System Settings

#### Scenario: Open settings
- **WHEN** the user clicks the row's button
- **THEN** System Settings opens at Privacy & Security › Accessibility

### Requirement: Grants take effect without a restart
arautils SHALL detect a permission being granted while it is running, update the onboarding window, and activate the dependent features without requiring a relaunch.

#### Scenario: Grant while onboarding is open
- **WHEN** the user enables arautils under Accessibility in System Settings
- **THEN** within two seconds the row shows as granted and the switcher shortcuts become active

### Requirement: Revocation degrades safely
If Accessibility is revoked while arautils is running, arautils SHALL release the switcher shortcuts, close any open switcher, and report the missing permission in its menu.

#### Scenario: Revoke while running
- **WHEN** the user disables arautils under Accessibility
- **THEN** ⌥⇥ is delivered to the frontmost app again
- **AND** the menu shows the missing-permission status line

### Requirement: Permissions are reachable later
The menu SHALL offer Permissions…, which opens the onboarding window showing current status at any time.

#### Scenario: Reopen
- **WHEN** the user chooses Permissions… from the menu
- **THEN** the onboarding window opens showing the current state of each permission

### Requirement: Screen Recording is optional
arautils SHALL treat Screen Recording as optional: the switcher SHALL work fully without it, showing app icons in place of thumbnails, and onboarding SHALL present it as optional with a plain explanation of what it adds.

#### Scenario: Declined
- **WHEN** the user grants Accessibility but not Screen Recording
- **THEN** the switcher works and tiles show app icons

#### Scenario: Onboarding row
- **WHEN** the onboarding window is open
- **THEN** it shows a Screen Recording row marked as optional, explaining that it enables window previews, with a button that leads to the matching System Settings pane

### Requirement: Screen Recording takes effect at the next start
Because macOS applies Screen Recording to an app when it starts, arautils SHALL say so next to the permission and SHALL begin capturing thumbnails the next time it starts after the permission is granted.

#### Scenario: Granted while running
- **WHEN** the user enables Screen Recording for arautils while it is running
- **THEN** the row explains that previews appear after arautils restarts
- **AND** thumbnails are captured after the next launch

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
- **THEN** it explains how to start arautils and exits without asking for any permission

### Requirement: Permission requests name arautils
arautils SHALL request permissions only while it is the process macOS holds responsible for itself, so that prompts and grants name arautils and never the app that started it.

#### Scenario: Started from another app's shell
- **WHEN** the app's executable is started directly from a shell inside another app
- **THEN** arautils starts itself through Launch Services and the first process exits without asking for a permission

#### Scenario: Already running
- **WHEN** the executable is started directly while arautils is running
- **THEN** the running copy is kept and no second copy remains

#### Scenario: Responsibility unknown
- **WHEN** macOS does not say which process is responsible
- **THEN** arautils starts normally
