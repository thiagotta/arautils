# Larger app icon on tiles

## Why
The user finds the app icon on the tiles too small. At 16 pt it is the weakest element, although the icon is how a window is recognised before its title is read.

## What changes
- The icon is 40% as tall as the picture and sits over its bottom-left corner, with the title beside it.
- Narrow tiles are a little wider, so that titles keep the room they had.
- Until a window has a picture, its tile shows a faint window symbol instead of a second, even larger icon.

## Impact
`switcher-panel` and `window-thumbnails`. Without Screen Recording, tiles keep the icon in the middle.
