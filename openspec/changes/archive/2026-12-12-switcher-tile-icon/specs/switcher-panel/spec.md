# Spec Delta

## MODIFIED Requirements

### Requirement: Tiles show a thumbnail when one is available
With thumbnails enabled, a tile SHALL show its window's thumbnail, scaled to fit the slot without distortion, with the app's icon over the bottom-left corner of the slot and the title beside the icon. The icon SHALL be large enough to recognise the app at a glance. With thumbnails off, the icon SHALL be in the middle of the slot and the title below it.

#### Scenario: Thumbnail available
- **WHEN** a thumbnail exists for a listed window
- **THEN** its tile shows the thumbnail, undistorted, with the app icon over its corner and the title beside the icon

#### Scenario: No thumbnail
- **WHEN** thumbnails are enabled and none exists for a listed window
- **THEN** its tile shows a placeholder in the slot, with the icon and title where they are on other tiles

#### Scenario: Thumbnails off
- **WHEN** Screen Recording is not allowed
- **THEN** each tile shows its app icon once, in the middle

### Requirement: Tiles take the shape of their window
When thumbnails are enabled, a tile's width SHALL follow its window's aspect ratio, limited to between 1.2 and 2.2 times the slot height, and SHALL NOT change while the panel is visible.

#### Scenario: Wide and tall windows
- **WHEN** an ultra-wide window and a tall narrow window are listed
- **THEN** the wide window's tile is wider than the tall window's, and both stay within the limits

#### Scenario: Capture arrives
- **WHEN** a thumbnail arrives for a tile that was showing a placeholder
- **THEN** the tile keeps its frame, and its icon and title stay where they are
