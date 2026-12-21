## MODIFIED Requirements

### Requirement: Acting on a capture from the corner
While the pointer is on the picture, its line SHALL be replaced by buttons, without changing the size of the panel: Copy when this capture was not put on the clipboard, Save when it has no file, Show in Finder when it has one, Pin, Delete, and Close. Copy and Save SHALL do what capturing with that setting does and then say so in the line. Show in Finder, Pin, Delete and Close SHALL remove the picture.

#### Scenario: Save after copying
- **WHEN** captures are only copied and the user clicks Save
- **THEN** the file is written to the chosen folder, the line says "Copied and saved to Screenshots", and Show in Finder replaces Save

#### Scenario: Copy after saving
- **WHEN** captures are only saved and the user clicks Copy
- **THEN** the capture is on the clipboard and the line says "Copied and saved to Screenshots"

#### Scenario: Show in Finder
- **WHEN** the capture has a file and the user clicks Show in Finder
- **THEN** a Finder window shows the file selected and the picture goes

#### Scenario: Pin
- **WHEN** the user clicks Pin
- **THEN** the picture leaves the corner and the capture is pinned

#### Scenario: Saving from the corner fails
- **WHEN** the user clicks Save and the folder is not available
- **THEN** the corner says "Copied, but could not save to Screenshots." without the picture
