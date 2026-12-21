# capture-output Specification

## Purpose

Defines what a capture contains, whether it is copied or saved, and how the user learns that it worked or why it did not.

## Requirements

### Requirement: Captures keep every pixel
A capture SHALL have the display's own resolution and colours, with edges on whole pixels, and SHALL state its resolution so that it appears at its original size. It SHALL NOT contain the pointer.

#### Scenario: Retina display
- **WHEN** an area of 640 × 400 points is captured on a display with two pixels per point
- **THEN** the picture has 1280 × 800 pixels and is pasted at 640 × 400 points

#### Scenario: Between pixels
- **WHEN** the pointer stops between two pixels
- **THEN** the selection includes the pixel it touches, and no edge of the capture is blended

### Requirement: Captures are copied, saved or both
Captures SHALL be copied to the clipboard at first. The user SHALL be able to have them saved instead, or both. The clipboard SHALL be left alone when captures are only saved, unless saving fails.

#### Scenario: Copied
- **WHEN** captures are copied and the user captures an area
- **THEN** it can be pasted into other apps, and no file is written

#### Scenario: Saved
- **WHEN** captures are only saved
- **THEN** a file appears in the chosen folder and the clipboard has what it had before

### Requirement: Saved files
Files SHALL be PNG, named after the date and time, in Screenshots inside the Pictures folder unless another folder is chosen. A missing default folder SHALL be created. An existing file SHALL NOT be replaced.

#### Scenario: First file
- **WHEN** the first capture is saved on 14 December 2026 at 14:41:37
- **THEN** the Screenshots folder is created and contains "Screenshot 2026-12-14 at 14.41.37.png"

#### Scenario: Twice in a second
- **WHEN** a second capture is saved within the same second
- **THEN** its name ends in "(2)" and the first file is unchanged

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

### Requirement: Problems are reported and lose nothing
When a capture cannot be taken or saved, AraUtils SHALL say so in the same corner. A capture that could not be saved SHALL be on the clipboard instead.

#### Scenario: Folder not available
- **WHEN** captures are only saved and the chosen folder is on a disk that is not connected
- **THEN** the capture is copied, and the message says that it could not be saved and was copied instead

#### Scenario: Capture failed
- **WHEN** macOS does not deliver a picture
- **THEN** the message says that the screen could not be captured and where to check the permission, and the clipboard is unchanged

### Requirement: Captures stay on the Mac
AraUtils SHALL NOT send captures anywhere, and SHALL keep no copy other than on the clipboard and in the chosen folder.

#### Scenario: After copying
- **WHEN** a capture has been copied and its confirmation has gone
- **THEN** AraUtils has written it to no file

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
