# UX: Search windows and browser tabs

## Job
"I know what it is called; take me there."

## Moments that matter
1. Start: S, let go, type. Nothing moves when the field appears.
2. Type: results in the same frame, the best one selected.
3. Go: Return.

## Flow
| State | What the user sees | Leaves by |
|---|---|---|
| Switching | Panel as before | S → Searching |
| Searching, no text | Field above the same tiles | typing → Results; Return → selected window; Escape → closed |
| Results | Matching windows, then "Tabs" with rows | Return or click → there; Escape, click outside, other app → closed |
| Nothing found | Field and one line | typing on; Escape |

Unhappy paths: no permission for a browser → line under the results; refused → settings only; browser hangs → its tabs are missing; window closes while searching → gone from the results, selection to its neighbour.

## Surface
- Field: 36 pt high, radius 12, `quaternary` fill, magnifier and text 17 pt, across the panel's width; `space.sm` below it. Above the tiles, so the panel's top edge moves up by 44 pt and the tiles stay.
- Panel: at least 640 pt wide, top edge and width fixed while searching, height by content between one line and the space below.
- Tiles: as before, at the size they had. Centred without text, from the left with text.
- "Tabs": `type.section` in secondary colour, then rows of 44 pt: app icon 24, title `type.tileTitle`, address 11 pt secondary below it, both cut at the end. Selection as on tiles.
- Highlight: what matched is bold; the rest of that title turns secondary.
- Permission line: 11 pt secondary with a small button, below the results, outside the scrolling part.

## Input
| Input | Result |
|---|---|
| S with the modifier held | Start searching |
| Letters, editing keys, ⌘A C V X Z, ← → | The field |
| ↓ ↑ | Row below or above; at the edge the next or previous result |
| ⇥ ⇧⇥, and the switcher's own shortcut | Next, previous |
| Return, click | Go there |
| Escape, click outside | Close |
| Pointer on a tile | Selects, shows its window buttons |

Other ⌘ combinations are swallowed. Window action keys are letters, so they are text here; the buttons on tiles still work.

## Motion
None.

## Copy
| Where | Text |
|---|---|
| Field | Search windows and tabs / Search windows |
| Nothing found | No matches |
| Section | Tabs |
| Permission line | Tabs in Safari and Google Chrome are not included. · Allow… |
| Menu | Search Windows… · Or press S in the switcher |
| Settings, Search | Find browser tabs · By title and address, also in private windows. AraUtils does not save or send them. |
| Browser rows | Allowed · Allow… · Not open: "Open it to see or change its access." · "Refused in System Settings, under Automation." Open Settings… |
| macOS prompt | AraUtils finds your open tabs by title and address when you search, and switches to the one you choose. |

## Budgets
| Interaction | Target | Measured by |
|---|---|---|
| Key to results, 40 windows and 300 tabs | 16 ms | unit test, signpost `switcher.search` |
| Tabs of one browser | 300 ms | log |

## Alternatives considered
- Typing starts the search at once: W, M, F, H and Q already act on windows.
- Space: ⌥Space and ⌘Space belong to launchers.
- A field that is always there: discoverable, but every switch would carry it. The menu item makes it findable.
- Everything as a list: loses the pictures, which tell windows with the same title apart.
- Tabs as tiles: only the active tab has a picture, and addresses need width.
