## MODIFIED Requirements

### Requirement: A capture is confirmed
After a capture, a small picture of it SHALL appear in the lower right corner of the display it came from, saying whether it was copied, saved or both. It SHALL appear only once that is true, and SHALL stay 5 seconds, and while the pointer is on it, until 2 seconds after the pointer leaves. It SHALL NOT take the keyboard, and the app in front SHALL stay active.

#### Scenario: Copied
- **WHEN** a capture is on the clipboard
- **THEN** its picture appears with "Copied"

#### Scenario: Pointer on it
- **WHEN** the pointer rests on the picture for ten seconds and then leaves
- **THEN** the picture stays all that time, and goes 2 seconds after the pointer left

#### Scenario: Next capture
- **WHEN** the user starts another capture while the confirmation is showing
- **THEN** the confirmation goes first and is not in the new capture

#### Scenario: Keyboard
- **WHEN** the user types while the picture is showing, or clicks it
- **THEN** the keys go to the app in front, which stays active

#### Scenario: VoiceOver
- **WHEN** VoiceOver is on and a capture is copied
- **THEN** it says "Copied"

## ADDED Requirements

### Requirement: Acting on a capture from the corner
While the pointer is on the picture, its line SHALL be replaced by buttons, without changing the size of the panel: Copy when this capture was not put on the clipboard, Save when it has no file, Show in Finder when it has one, Delete, and Close. Copy and Save SHALL do what capturing with that setting does and then say so in the line. Show in Finder, Delete and Close SHALL remove the picture.

#### Scenario: Save after copying
- **WHEN** captures are only copied and the user clicks Save
- **THEN** the file is written to the chosen folder, the line says "Copied and saved to Screenshots", and Show in Finder replaces Save

#### Scenario: Copy after saving
- **WHEN** captures are only saved and the user clicks Copy
- **THEN** the capture is on the clipboard and the line says "Copied and saved to Screenshots"

#### Scenario: Show in Finder
- **WHEN** the capture has a file and the user clicks Show in Finder
- **THEN** a Finder window shows the file selected and the picture goes

#### Scenario: Saving from the corner fails
- **WHEN** the user clicks Save and the folder is not available
- **THEN** the corner says "Copied, but could not save to Screenshots." without the picture

### Requirement: Deleting a capture
Delete SHALL move the capture's file to the Trash, and SHALL empty the clipboard when it still holds this capture and nothing copied since. It SHALL NOT touch anything else.

#### Scenario: Saved and copied
- **WHEN** a capture was copied and saved and the user clicks Delete
- **THEN** the file is in the Trash, the clipboard is empty, and the picture goes

#### Scenario: Something copied since
- **WHEN** the user copied text after the capture and then clicks Delete
- **THEN** the text stays on the clipboard

#### Scenario: File gone
- **WHEN** the file was moved or renamed and the user clicks Delete
- **THEN** the corner says "The file could not be moved to the Trash."

### Requirement: Dragging a capture out
The picture SHALL be a drag source. Dropped where files are taken, it SHALL arrive as a PNG file with the name a saved capture gets, or as the saved file itself when there is one; dropped where only pictures are taken, as the picture. A capture that was not saved SHALL be written only where it is dropped. After a drop the picture SHALL go; after a cancelled drag it SHALL stay.

#### Scenario: Into a folder
- **WHEN** a capture that was only copied is dragged onto a Finder window
- **THEN** "Screenshot 2026-12-14 at 14.41.37.png" appears there, and nowhere else

#### Scenario: Into a message
- **WHEN** the picture is dropped into an app that takes pictures but not files
- **THEN** the picture arrives there, and no file is written

#### Scenario: Cancelled
- **WHEN** the user drags the picture and presses Escape
- **THEN** nothing is written and the picture stays
