# AraUtils design system

Single source of truth for visual tokens and reusable patterns. Code reads these values from `AraDesign.Tokens`; change both together. Maintained through the `ux-design` skill.

## Tokens

### Spacing (pt, 4 pt grid)

| Token | Value | Use |
|---|---|---|
| `space.xs` | 4 | icon-to-badge, tight pairs |
| `space.sm` | 8 | tile gap, tile inner padding, icon-to-label |
| `space.md` | 12 | settings row gap |
| `space.lg` | 16 | HUD panel padding |
| `space.xl` | 24 | window content margins |

### Radii (pt, concentric; continuous corners, except tiles, whose selection border needs circular ones)

| Token | Value | Use |
|---|---|---|
| `radius.panel` | 28 | HUD panel |
| `radius.tile` | 12 | tile (= panel radius − panel padding) |
| `radius.thumb` | 6 | thumbnail slot inside a tile (≈ tile radius − tile padding, floor 6) |
| `radius.badge` | capsule | state badges |

### Type (SF Pro, system)

| Token | Size / weight | Use |
|---|---|---|
| `type.tileTitle` | 12 medium | tile label |
| `type.count` | 10 semibold, monospaced digits, white | badge of an app |
| `type.desktopNumber` | 11 bold, monospaced digits, white | number in the desktop badge |
| `type.search` | 17 regular | search field |
| `type.measure` | 11 medium, monospaced digits, white | size of a selection |
| `type.section` | 11 semibold, secondary colour | heading among results |
| `type.caption` | 11 regular, secondary colour | address of a tab, notes in the panel |
| `type.empty` | 13 regular, secondary colour | empty-state line |
| `type.body` | 13 regular | windows, onboarding text |
| `type.headline` | 13 semibold | onboarding row titles |
| `type.title` | 22 bold | onboarding heading |

### Colour roles

| Role | Source |
|---|---|
| Primary text | `labelColor` |
| Secondary text | `secondaryLabelColor` |
| Selection fill | `controlAccentColor` at 22% |
| Selection ring | `controlAccentColor`, 2 pt (3 pt under Increase Contrast) |
| Resting selection (release will not switch) | ring `secondaryLabelColor`, fill `labelColor` at 10% |
| Window controls | `systemRed`, `systemYellow`, `systemGreen`, with black symbols at 70% |
| Brand | `#2748C4`, the blue of the app icon; same in light and dark |
| Desktop badge fill | brand |
| App badge fill (`color.countFill`) | `systemRed` |
| Hover fill | `labelColor` at 8% |
| Field fill | `labelColor` at 8% |
| Thumbnail placeholder fill | `labelColor` at 6% |
| Hairline | `separatorColor`, 1 physical pixel |
| Thumbnail outline | hairline, drawn on the edge of every thumbnail |
| Badge fill | black at 65% in both appearances, white symbol, hairline white outline at 50% |
| Capture dimming (`captureDim`) | black at 25%, in both appearances |
| Capture edge (`captureEdge`, `captureEdgeOutline`) | white, 1 pt (2 pt under Increase Contrast), with a black hairline outside |
| Magnifier grid (`captureGrid`) | black at 15% |
| Clear room in the editor (`editorClearA`, `editorClearB`) | checkerboard of 8-pt squares, white and 88% white, in both appearances |
| Spotlight dimming (`Marks.spotlightDim`) | black at 50% over the capture outside spotlights; marks are not dimmed |
| Highlighter (`Marks.highlighterAlpha`) | the mark colour at 45%, multiplied, 12, 20 or 32 pt wide |
| Pixelate (`Marks.pixelBlock`) | blocks of 12 pt, each the average of its pixels |
| Drop zone preview (`dropZoneFill`, `dropZoneEdge`) | accent at 20% with a 2-pt accent edge (3 pt under Increase Contrast), radius `tile` |

### Motion

| Token | Value | Use |
|---|---|---|
| `motion.showDelay` | 100 ms | default delay before the switcher appears, measured from key press; the user can choose 0, 200 or 300 ms |
| `motion.hotPath` | none | summon, selection, dismiss |
| `motion.thumbnail` | 5 s | how long the picture of a capture stays in the corner |
| `motion.afterHover` | 2 s | how long it stays after the pointer leaves it |
| `motion.problem` | 5 s | how long a problem stays |
| `motion.standard` | 200 ms ease-out | non-hot-path transitions |

## Patterns

### HUD panel

Borderless non-activating panel above all windows, centred on the screen in use. Liquid Glass container (`NSGlassEffectView`, regular style) with `radius.panel`, `space.lg` padding and the system shadow. Under Reduce Transparency: opaque `windowBackgroundColor` with a hairline border. Never activates the app, and becomes the key window only for a search.

### Switcher tile

```
┌──────────────────────────┐  tile: radius.tile, padding space.sm
│ ┌──────────────────────┐ │
│ │                      │ │  slot: height by size class (112 / 88 / 72; see below),
│ │      thumbnail       │ │        width = aspect × height, clamped 1.2–2.2 × height,
│ │                      │ │        radius.thumb; placeholder = `macwindow`, tertiary
│╭────╮──────────────────┘ │  app icon: 40% of the slot height, over the picture's corner,
│╰────╯ Window title…      │        down to the bottom of the label row
└──────────────────────────┘  label row: 20 pt, space.xs after the icon, type.tileTitle,
                                      truncating tail
```

Without pictures (no Screen Recording) the app icon is in the middle of the slot at 56% of its height, and the title has the whole row.

The slot heights are tried from the largest down until everything fits. The user chooses where to start: Small 88, Medium 112 (default), Large 160 (then 136).

State badges sit in the slot's top-leading corner: `minus` (minimised), `eye.slash` (app hidden), `arrow.up.left.and.arrow.down.right` (full screen); 18 pt capsule in the badge fill. The fill does not follow the system appearance, because the thumbnail beneath it doesn't either.

The desktop badge sits in the slot's top-trailing corner, its top level with the state badge: a small screen on a stand, 20 pt high and at least 23 pt wide, in the desktop badge fill with the badge outline, and the desktop's number in it. It appears only for windows on another ordinary desktop. Pointing at it and VoiceOver say "Desktop 2".

The app badge, the one the Dock shows, sits on the top-right corner of the app icon and 4 pt beyond it: a capsule 16 pt high and at least as wide, with the badge outline. It grows to the left, over the icon, so it never reaches the title. At most four characters; larger numbers are "999+", other long texts "•". Only the first tile of an app has it.

An app without windows has its icon in the middle of the slot whether or not pictures are on, its name below in the secondary colour, the narrowest slot, and no window controls.

Window controls replace the state badge on the tile the pointer was moved onto: close, minimise, full screen, as 18 pt circles `space.xs` apart, in the order and colours of a window's own buttons. The desktop badge makes way if it does not fit beside them.

The selection ring says what releasing the hold modifier does: accent colour when it switches to the window, grey when it does not, which is the case after an action on that window.

### Search in the switcher

A field of 36 pt, `radius.tile`, with a magnifier, above the tiles; the panel's top edge goes up by field and gap, so the tiles stay. Panel at least 640 pt wide. While typing, top edge, width and tile size stay and only the height follows the results, which start at the left. Tabs are rows of 44 pt below a heading: icon 24 pt, title, address. Selection as on tiles.

What matched is bold and the rest of that text turns secondary. If the match would be cut off, the text starts with "…" shortly before it.

A note below the results, outside what scrolls: one caption line and one small button.

### Capture overlay

One borderless panel per display, above everything including the menu bar. Clear until the frozen picture is there, then the picture at its exact size under `captureDim`. What is chosen is not dimmed: an area has the capture edge around it, a window `selectionFill` and the selection ring. The edge lies outside the selection, and inside the display where the two meet.

The size is a capsule in the badge fill, `type.measure`, 20 pt high, `space.sm` below the lower right corner of the selection; above it when there is no room below, and inside when there is none at all. Crosshair for an area, arrow for a window. No animation.

Magnifier: `Capture.magnifierPixels` (15) pixels across at `Capture.magnifierZoom` (8 pt each), so 120 pt, drawn without smoothing, `radius.tile`, with the capture edge around it, a grid in `captureGrid` and the pixel under the pointer framed by the capture edge. `space.xl` below and right of the pointer, on the other side where there is no room, and away from the size label. Beyond the display it is black. Only while an area is chosen or drawn.

Handles of a selection that is adjusted: `Capture.handleSize` (8 pt) squares in the capture edge colour with a hairline of the outline, at the corners and, on sides of 40 pt or more, in the middle. The system's frame resize pointers over them, open and closed hand inside.

### Confirmation in the corner

HUD background with `radius.tile` and `space.sm` padding, `space.lg` from the lower right corner of the visible area. The picture fits into 200 × 120 pt and is never enlarged, with `radius.thumb` and the thumbnail outline; one line below in `type.tileTitle`. A problem has no picture but a red `exclamationmark.triangle.fill` and as many lines as it needs, 280 pt wide, takes no clicks and stays `motion.problem`. Appears and goes without animation.

The picture of a capture takes the pointer but never the keyboard; the app in front stays active. With the pointer on it, the line gives way to a row of borderless 24 × 20 pt buttons with 13 pt symbols in `secondaryLabelColor` (`labelColor` and a `selectionFill` rect of `radius.thumb` under the pointer), `space.xs` apart, Close alone at the right end. The panel is never narrower than that row, so hovering changes nothing else. Open hand over the picture, which can be dragged out.

### Onboarding / permission window

Standard titled window, 480 pt wide, `space.xl` margins. App icon, `type.title` heading, one row per permission: status symbol (green `checkmark.circle.fill` or secondary `circle`), `type.headline` name, `type.body` reason in secondary colour, one trailing button. Every button that is still to be used is prominent; a finished row has a check mark and "Allowed" instead. Rows update live when a grant is detected. Advice that is not a missing step uses the same row with an orange `exclamationmark.triangle.fill` and a plain button.

### Settings window

Titled window of 680 × 480 pt that never changes size, with a sidebar of 180 pt: General for the app, then the pages of each utility below its name. One subject per page, as a grouped `Form` that fits without scrolling; only lists that the user fills may be longer. The title bar has the page, and the utility as subtitle. Changes apply at once. Labels name what is shown or what happens; a second line explains only what the label cannot. Problems replace that line, next to the control they are about, in the text colour behind a red symbol. Choices with three or four sensible values are segmented or a menu, never a slider.

Shortcut field: 120 pt minimum, radius 6, symbols in the order ⌃⌥⇧⌘. While recording it has an accent ring and shows the modifiers as they go down. Without a shortcut it says "Add Shortcut" in the secondary colour. A button before it goes back to the default (↺) or removes the shortcut (✕). Problems that need attention but do not stop anything have an orange symbol.

Legend rows: a label in `type.body` and, at the trailing end, the keys in `secondaryLabelColor`, as on Window Layout › Keyboard; a closing caption line in `type.caption`. The field for keys held with the arrows says "⌃⌥ Arrows", and "Add Keys" when empty, since it records modifiers rather than one shortcut.

### Windows and the Dock

Any ordinary window goes through `AppWindows`: while one is open, AraUtils is in the Dock, ⌘⇥ and its own switcher. A button that leads to System Settings brings its window back once the thing is allowed (`ReturnTrip`), above the others but without taking the keyboard.

### Menu bar item

The macaw's head in one colour on an 18 pt canvas, crossed out while the switcher is off; the head does not move. A template image, so the menu bar chooses its colour. The line between head and beak is 0.7 pt and the one inside the beak 0.5 pt; thinner lines turn grey. Plain `NSMenu`: status lines when something needs attention, Search Windows…, Settings… (⌘,), Permissions…, About AraUtils, Quit AraUtils (⌘Q).

### Icons

`Resources/IconArt.af` (Affinity) is the source, with one artboard per icon. The exported PDFs next to it are what ships, so building needs no Affinity:

| Artboard | Exported as | Used for |
|---|---|---|
| `AppIcon` | `AppIcon.pdf` | `AppIcon.icns`, made by `swift scripts/make-app-icon.swift` |
| `MenuBarIcon` | `MenuBarIcon.pdf` | Menu bar, switcher on |
| `MenuBarIconOff` | `MenuBarIconOff.pdf` | Menu bar, switcher off |

After changing the artwork, export the artboards as PDF under the same names and run the script. The menu bar artboards hold one black shape without a background; only its outline counts.

App icon: a blue macaw (`#2748C4`) whose face is a yellow gear (`#FFC531`, eye `#151A33`), dark upper beak (`#262A35`), yellow lower beak, cream background (`#F6EFDD`). The `.icns` has no picture under 64 px, because macOS 26 puts those on a grey plate. The macaw stands for AraUtils as a whole; a utility keeps its own symbol, such as `rectangle.on.rectangle` for the window switcher.
