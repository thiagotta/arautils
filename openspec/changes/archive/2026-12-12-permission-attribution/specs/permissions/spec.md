# Spec Delta

## ADDED Requirements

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
