# Spec Delta

## REMOVED Requirements

### Requirement: Stale grants are explained
**Reason**: AraUtils now replaces a stale entry itself.
**Migration**: None.

## MODIFIED Requirements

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

## ADDED Requirements

### Requirement: Asking replaces a stale entry
When the user asks for a missing permission, AraUtils SHALL first clear its own existing entry for it, so that an entry made for an earlier signature cannot block the new request. It SHALL NOT clear a permission that is in effect, or any other app's entry.

#### Scenario: Entry from an earlier signature
- **WHEN** System Settings shows AraUtils switched on but the permission is not in effect, and the user clicks Allow…
- **THEN** the old entry is cleared and the system prompt appears

#### Scenario: Allowed a moment ago
- **WHEN** Screen Recording was allowed while AraUtils was running and the user clicks the button before the row updates
- **THEN** the permission is kept and the row shows the check mark
