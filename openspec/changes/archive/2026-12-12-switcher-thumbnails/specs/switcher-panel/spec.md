# Spec Delta

## ADDED Requirements

### Requirement: Tiles show a thumbnail when one is available
A tile SHALL show its window's thumbnail in place of the large app icon whenever a thumbnail is available, scaled to fit the tile's slot without distortion, while keeping the small app icon beside the title.

#### Scenario: Thumbnail available
- **WHEN** a thumbnail exists for a listed window
- **THEN** its tile shows the thumbnail, undistorted, with the small app icon and title beneath

#### Scenario: No thumbnail
- **WHEN** no thumbnail exists for a listed window
- **THEN** its tile shows the large app icon in the slot

### Requirement: Tiles take the shape of their window
When thumbnails are enabled, a tile's width SHALL follow its window's aspect ratio, limited to between 1.0 and 2.2 times the slot height, and SHALL NOT change while the panel is visible.

#### Scenario: Wide and tall windows
- **WHEN** an ultra-wide window and a tall narrow window are listed
- **THEN** the wide window's tile is wider than the tall window's, and both stay within the limits

#### Scenario: Capture arrives
- **WHEN** a thumbnail arrives for a tile that was showing an icon
- **THEN** the tile keeps its frame
