# UX review: Larger app icon on tiles

## Plan review — 2026-12-12
| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Major | The icon takes 24 pt from the title, so narrow tiles said "Screens…". | Narrowest tile 1.2 instead of 1.0 |
| 2 | Major | A tile waiting for its picture would show two large icons, or move its title when it arrives. | Icon and title stay; a faint symbol marks the missing picture |

## Screen review — 2026-12-12
Looked at: `switcher-thumbs-*` with 14 and 40 windows, `switcher-five` without pictures, light and dark.

| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | — | Apps stand out at every size; badges, desktop label and controls are at the top and stay clear of the icon. | — |
| 2 | Minor | With 40 windows narrow titles are still cut ("Shoppin…"). | At the smaller size they were before as well; search will help |

Not seen live: the icon over real windows.
