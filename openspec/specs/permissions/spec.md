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
