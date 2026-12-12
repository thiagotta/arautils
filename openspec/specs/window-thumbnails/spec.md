# window-thumbnails Specification

## Purpose

Defines the window thumbnails shown in the switcher: what they depict, when they are captured, and the limits that keep capturing cheap and unobtrusive.

## Requirements

### Requirement: Thumbnails show the window's current contents
When Screen Recording is granted, each listed window that is on screen SHALL be captured as an image of its contents, without its shadow and without the pointer, at no more than the pixel size at which it is displayed.

#### Scenario: Visible window
- **WHEN** the switcher is shown and a listed window is on screen
- **THEN** its tile shows an image of the window's current contents

#### Scenario: Never larger than needed
- **WHEN** a 2560×1440 window is captured for a tile whose slot is 112 points high on a 2× display
- **THEN** the captured image is no taller than 224 pixels

### Requirement: The panel never waits for thumbnails
The panel SHALL appear with whatever thumbnails are already cached and SHALL fill in new captures as they arrive, without changing any tile's position or size.

#### Scenario: Cold cache
- **WHEN** the switcher is shown and no thumbnail has been captured yet
- **THEN** the panel appears immediately with app icons, titles and placeholders
- **AND** each thumbnail replaces its placeholder when its capture completes, with nothing else moving

#### Scenario: Warm cache
- **WHEN** the switcher is shown and a window was captured earlier
- **THEN** its tile shows the earlier image in the first frame and updates it when the new capture completes

### Requirement: Windows that cannot be captured keep their last image
A minimised window, or a window whose capture fails, SHALL show its most recent thumbnail if one exists and a placeholder with its app icon otherwise.

#### Scenario: Minimised after being seen
- **WHEN** a window was captured and is then minimised
- **THEN** its tile shows the last captured image together with the minimised badge

#### Scenario: Never captured
- **WHEN** a minimised window has never been captured
- **THEN** its tile shows the placeholder and the app icon

### Requirement: Capturing is bounded
Captures SHALL run only while the switcher panel is visible, no more than two at once, and thumbnails of windows that close SHALL be discarded.

#### Scenario: Many windows
- **WHEN** the switcher is shown with 30 windows
- **THEN** at most two captures are in progress at any moment, starting with the tiles nearest the selection

#### Scenario: Switcher not in use
- **WHEN** the switcher panel is not visible
- **THEN** AraUtils captures nothing and the system's screen-recording indicator stays off

#### Scenario: Quick tap
- **WHEN** the user switches with a quick tap that never shows the panel
- **THEN** nothing is captured

#### Scenario: Window closes
- **WHEN** a window closes
- **THEN** its cached thumbnail is released

### Requirement: Nothing is captured without permission
Without Screen Recording permission AraUtils SHALL NOT attempt any capture and SHALL NOT trigger the system's permission prompt on its own.

#### Scenario: Permission not granted
- **WHEN** the switcher is shown without Screen Recording permission
- **THEN** tiles show app icons and no system prompt appears

### Requirement: Windows on other Spaces keep their last picture
AraUtils SHALL NOT capture windows on Spaces that are not showing. Their tiles SHALL show the last picture taken, or the app icon when there is none.

#### Scenario: Seen earlier
- **WHEN** a window was pictured in the switcher and the user then moves to another desktop
- **THEN** its tile still shows that picture
