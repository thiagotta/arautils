# Spec Delta

## MODIFIED Requirements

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
