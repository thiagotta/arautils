# Spec Delta

## ADDED Requirements

### Requirement: Comes back after a permission restart
When System Settings quits AraUtils to apply a permission, or the user clicks Restart, AraUtils SHALL open again by itself and show the setup window. It SHALL NOT reopen after any other quit.

#### Scenario: Quit & Reopen
- **WHEN** the user chooses Quit & Reopen in System Settings
- **THEN** AraUtils runs again within a few seconds, with the setup window showing the permission as allowed

#### Scenario: Ordinary quit
- **WHEN** the user quits AraUtils from its menu, or logs out
- **THEN** it stays closed
