## ADDED Requirements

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
