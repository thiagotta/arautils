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
After a capture, a small picture of it SHALL appear for two seconds in the lower right corner of the display it came from, saying whether it was copied, saved or both. It SHALL appear only once that is true, and SHALL NOT take clicks or the keyboard.

#### Scenario: Copied
- **WHEN** a capture is on the clipboard
- **THEN** its picture appears with "Copied"

#### Scenario: Next capture
- **WHEN** the user starts another capture while the confirmation is showing
- **THEN** the confirmation goes first and is not in the new capture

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
