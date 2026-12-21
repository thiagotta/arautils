# capture-text Specification

## Purpose

Defines how text and codes in a chosen part of the screen are read and copied.

## Requirements

### Requirement: Capturing text
Capture Text SHALL let the user choose an area or a window exactly as for an area capture, and SHALL then copy the text in it to the clipboard as plain text, one line per line on screen, in reading order. Choosing SHALL say "Select the text". The previous area SHALL NOT change.

#### Scenario: Two lines
- **WHEN** the user captures text over "Hello" with "World" below it
- **THEN** the clipboard holds "Hello\nWorld" as plain text, and the corner says "Copied 2 lines of text"

#### Scenario: A window
- **WHEN** the user presses Space while capturing text and clicks a window
- **THEN** the text of that window is copied

### Requirement: Codes are read before text
When the chosen part holds QR or other codes with text in them, what they say SHALL be copied instead of the text around them, one code per line.

#### Scenario: QR code
- **WHEN** the user captures text over a QR code for "https://example.com" with a caption under it
- **THEN** the clipboard holds "https://example.com" and the corner says "Copied: https://example.com"

### Requirement: Nothing to read
When nothing can be read, the clipboard SHALL stay as it was, and the corner SHALL say why.

#### Scenario: No text
- **WHEN** the user captures text over a plain picture
- **THEN** the corner says "No text found in this area." and the clipboard is unchanged

#### Scenario: Reading fails
- **WHEN** Vision fails or takes longer than 3 seconds
- **THEN** the corner says "The text could not be read." and the clipboard is unchanged

### Requirement: Reading stays on the Mac
Text SHALL be read on the Mac. Neither the picture nor the text SHALL be sent anywhere or written to a file, and the picture SHALL NOT be copied.

#### Scenario: Copied text
- **WHEN** text has been captured with captures set to "Copied and saved"
- **THEN** only the text is on the clipboard, and no file was written
