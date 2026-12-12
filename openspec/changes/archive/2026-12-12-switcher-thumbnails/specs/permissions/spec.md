# Spec Delta

## ADDED Requirements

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
