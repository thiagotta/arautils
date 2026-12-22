# capture-editor Specification

## Purpose

Let a person mark up a capture before sharing it: draw, point, highlight, number steps, spotlight, crop, and cover or pixelate what nobody should see, then copy or save the result.

## Requirements

### Requirement: Opening the editor
A click on the picture in the corner that does not drag SHALL open the capture in an editor window and remove the picture from the corner. Edit in a pin's menu SHALL open the pinned capture, and the pin SHALL stay. The editor SHALL open on the screen the capture was taken on, with the capture fitted to the window and never shown above its size, the Pen and red chosen.

#### Scenario: From the corner
- **WHEN** the user clicks the picture in the corner
- **THEN** a window "Edit Capture" shows the capture, and the corner is empty

#### Scenario: Dragging is not opening
- **WHEN** the user drags the picture out of the corner
- **THEN** no editor opens

#### Scenario: From a pin
- **WHEN** the user chooses Edit in a pin's menu
- **THEN** the editor shows the pinned capture and the pin stays

### Requirement: Drawing with the pen
With Pen chosen, dragging SHALL draw a smooth line along the pointer's path, in the chosen colour and size, and add it when the pointer is let go. Holding Shift SHALL make it a straight line from where the drag began. Lines shorter than 4 points SHALL add nothing. A line just added SHALL be selected.

#### Scenario: Circling a button
- **WHEN** the editor opens and the user drags round a button
- **THEN** a red line circles the button, following the pointer

#### Scenario: Underlining
- **WHEN** the user drags under a word with Pen chosen while holding Shift
- **THEN** a straight red line underlines the word

### Requirement: Drawing marks
With Arrow, Box or Cover chosen, dragging on the capture SHALL draw that shape between where the drag began and where it is, in the chosen colour and size, and add it when the pointer is let go. Holding Shift SHALL keep arrows to steps of 45 degrees and boxes square. Drags shorter than 4 points SHALL add nothing. A shape just added SHALL be selected.

#### Scenario: An arrow
- **WHEN** the user drags from one button to another with Arrow and red chosen
- **THEN** a red arrow points from where the drag began to where it ended

#### Scenario: A square box
- **WHEN** the user drags with Box chosen while holding Shift
- **THEN** the box is square

#### Scenario: Escape while drawing
- **WHEN** the user presses Escape during a drag
- **THEN** nothing is added

### Requirement: Hiding with a cover
A cover SHALL be filled with the colour most common along its edge in the capture, and the pixels under it SHALL NOT be in any capture copied, saved or pinned from the editor.

#### Scenario: An address on a white page
- **WHEN** the user covers an email address on a white page
- **THEN** the cover is white, and the copied capture has only white pixels where the address was

### Requirement: Text
With Text chosen, a click SHALL put a text field there in the chosen colour and size. Return or a click elsewhere SHALL add the text; Escape or an empty field SHALL add nothing. A double-click on a text with Select chosen SHALL edit it.

#### Scenario: A label
- **WHEN** the user clicks with Text, types "Click here" and presses Return
- **THEN** "Click here" is on the capture at that place

### Requirement: Cropping
With Crop chosen, dragging SHALL dim what lies outside the area and show its size, and letting go SHALL keep only that area. The area SHALL lie within the current frame, including room added by marks past the edge. Marks outside it SHALL be cut off in the result.

#### Scenario: Tighter
- **WHEN** the user drags a crop round a dialog and lets go
- **THEN** only the dialog is shown, and Copy copies only the dialog

#### Scenario: Cutting room
- **WHEN** the frame grew for a note on the right and the user crops round the capture and the note only
- **THEN** room on other sides is cut and the note stays

### Requirement: Changing marks
With Select chosen, a click SHALL select the topmost mark under the pointer and a drag SHALL move it. Delete SHALL remove the selected mark. Choosing a colour or size SHALL apply it to the selected mark. Undo SHALL take back each mark, move, crop, change and deletion one at a time, and Redo SHALL bring them back.

#### Scenario: Wrong colour
- **WHEN** the user draws a red box, then chooses yellow
- **THEN** the box is yellow, and Undo makes it red again

#### Scenario: Undo everything
- **WHEN** the user crops, draws two arrows and presses ⌘Z three times
- **THEN** the capture is as it was when the editor opened

### Requirement: Getting the result out
Copy SHALL put the edited capture on the clipboard at the capture's full resolution. Save SHALL write it as a new file in the capture folder, named like a capture. Pin SHALL pin it. Done SHALL copy it, close the editor, and show it in the corner as a capture that was copied. The window's subtitle SHALL say what happened or what went wrong. The capture as it was before editing SHALL stay as it was.

#### Scenario: Done
- **WHEN** the user draws an arrow and clicks Done
- **THEN** the capture with the arrow is on the clipboard, the editor is closed, and the corner says "Copied"

#### Scenario: Save
- **WHEN** the user presses ⌘S
- **THEN** a new file "Screenshot <date> at <time>.png" with the marks is in the folder, and the subtitle says "Saved to Screenshots"

### Requirement: Closing
Escape with nothing being drawn or selected, ⌘W and the close button SHALL close the editor. When there are changes that were not copied or saved, a sheet SHALL ask "Copy the edited capture before closing?" with Copy, Don't Copy and Cancel.

#### Scenario: Unchanged
- **WHEN** the user opens the editor and presses Escape
- **THEN** it closes without asking

#### Scenario: Changed
- **WHEN** the user draws an arrow and presses ⌘W
- **THEN** the sheet asks, and Cancel keeps the editor open with the arrow

### Requirement: Edit menu
While a window of AraUtils is in front, the menu bar SHALL have an Edit menu with Undo, Redo, Cut, Copy, Paste, Delete and Select All, which act on the window in front.

#### Scenario: Undo from the menu
- **WHEN** the user draws an arrow in the editor and chooses Edit › Undo
- **THEN** the arrow is gone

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

### Requirement: Highlighting
With Highlighter chosen, dragging SHALL draw a wide translucent line along the pointer's path in the chosen colour, through which what lies under it stays readable. Holding Shift SHALL make it straight. Lines shorter than 4 points SHALL add nothing.

#### Scenario: Highlighting a line of text
- **WHEN** the user chooses Highlighter and yellow and drags along a line of black text
- **THEN** the line has a yellow band over it and the text stays black and readable

### Requirement: Ovals
With Oval chosen, dragging SHALL draw the ellipse inside the dragged rectangle in the chosen colour and size; holding Shift SHALL make it a circle.

#### Scenario: A circle
- **WHEN** the user drags with Oval chosen while holding Shift
- **THEN** a circle is drawn

### Requirement: Numbered steps
With Step chosen, letting go of the pointer SHALL place a disc in the chosen colour and size there, with a number one higher than the highest step on the capture, starting at 1.

#### Scenario: Three steps
- **WHEN** the user chooses Step and clicks three places
- **THEN** discs numbered 1, 2 and 3 are there

#### Scenario: After a deletion
- **WHEN** the user deletes step 2 of three and clicks again
- **THEN** the new disc is numbered 4, and 1 and 3 are unchanged

### Requirement: Spotlight
With Spotlight chosen, dragging SHALL keep the rectangle bright and dim the rest of the capture. Several spotlights SHALL dim the capture once, outside all of them. The dimming SHALL NOT darken marks, and spotlights SHALL stay on the capture and not grow the frame.

#### Scenario: One area
- **WHEN** the user drags a spotlight round a button
- **THEN** the button is as it was and the rest of the capture is darker, and an arrow drawn before is not darker

### Requirement: Pixelating
With Pixelate chosen, dragging SHALL turn the area into blocks of their average colour, 12 points a side, in the editor and in every result. Pixelated areas SHALL stay on the capture and not grow the frame. The tool's help SHALL say that text may still be guessed and Cover hides it.

#### Scenario: Blurring a name
- **WHEN** the user pixelates a name and copies the capture
- **THEN** the copied picture shows blocks where the name was

### Requirement: Tools that share a button
Pen and Highlighter, Box and Oval, and Cover and Pixelate SHALL each share a toolbar button that shows the tool last chosen of the two and has a menu of both. The keys P, H, R, O, B and X SHALL choose each tool directly, and N and S SHALL choose Step and Spotlight.

#### Scenario: From the menu
- **WHEN** the user opens the menu of the Box button and chooses Oval
- **THEN** the button shows an oval and Oval is chosen

#### Scenario: By key
- **WHEN** the user presses H
- **THEN** Highlighter is chosen and the Pen button shows a highlighter

### Requirement: Selecting over large areas
A click with Select SHALL pick a mark drawn over a spotlight, pixelated area or cover before the area itself.

#### Scenario: Arrow inside a spotlight
- **WHEN** a spotlight was added after an arrow inside it and the user clicks the arrow
- **THEN** the arrow is selected
