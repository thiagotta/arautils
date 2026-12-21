## ADDED Requirements

### Requirement: Drawing past the edge
With any drawing tool but Cover, the pointer SHALL draw past the capture's edge, up to the window's inner margin, and be held there beyond it. Letting go of a mark, or moving one, past the picture's frame SHALL grow the frame to take it in, in the same undo step. The picture SHALL stay where it is while the grown frame fits the window.

#### Scenario: Underline at the bottom edge
- **WHEN** the user draws a pen line that runs below the bottom of the capture and lets go
- **THEN** the picture is taller by the line's reach, the line is whole, and Copy gives a picture with that room clear

#### Scenario: Undo
- **WHEN** the user then presses ⌘Z
- **THEN** the line and the room are gone

#### Scenario: Room is clear
- **WHEN** the frame has grown past the capture
- **THEN** the editor shows the room as a checkerboard, and the result's room is transparent

### Requirement: Covers stay on the capture
A cover SHALL hide only what lies on the capture and SHALL NOT grow the frame.

#### Scenario: Cover past the edge
- **WHEN** the user drags a cover from inside the capture to past its edge
- **THEN** only the part on the capture is covered and the frame does not grow

## MODIFIED Requirements

### Requirement: Cropping
With Crop chosen, dragging SHALL dim what lies outside the area and show its size, and letting go SHALL keep only that area. The area SHALL lie within the current frame, including room added by marks past the edge. Marks outside it SHALL be cut off in the result.

#### Scenario: Tighter
- **WHEN** the user drags a crop round a dialog and lets go
- **THEN** only the dialog is shown, and Copy copies only the dialog

#### Scenario: Cutting room
- **WHEN** the frame grew for a note on the right and the user crops round the capture and the note only
- **THEN** room on other sides is cut and the note stays
