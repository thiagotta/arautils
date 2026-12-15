# UX: Capture an area, a window or the screen

## Job
Someone who wants to show a colleague a part of the screen takes exactly that part and pastes it, without leaving what they are doing.

## Moments that matter
1. **Summon.** The screen stands still and the crosshair is there, before the hand has reached the edge it wants.
2. **Release.** The selection is the result; there is nothing to confirm.
3. **Know.** It is clear that it worked and where the picture went.

## Flow
| State | What the user sees | Leaves by |
|---|---|---|
| Idle | Nothing | ⌘⇧2 or "Capture Area" → Freezing · ⌘⇧1 or "Capture Full Screen" → Delivering |
| Freezing | Still the live screen, already with the crosshair | Captured → Choosing area, or Dragging if the button is down by then · failed → Problem |
| Choosing area | Every display frozen and dimmed, crosshair | Drag → Dragging · Space → Choosing window · Escape, right-click → Idle · click without dragging → stays |
| Dragging | The selection undimmed with an edge, and its size | Release → Delivering · Escape, right-click → Choosing area · release with a side under 4 pt → Choosing area |
| Choosing window | The window under the pointer tinted | Click → Delivering · click where no window is → stays · Space → Choosing area · Escape, right-click → Idle |
| Delivering | The live screen again | On the clipboard or on disk → Confirmation · failed → Problem |
| Confirmation | Small picture and one line in the corner, 2 s | Time, or the next capture |
| Problem | One line in the same place, 5 s | Time, or the next capture |

Unhappy paths
- **Screen Recording missing:** the shortcut opens the setup window, where the row says what to do. Nothing is frozen.
- **Allowed but not restarted:** the same window, with its Restart button.
- **Displays, Space or key focus change while choosing, or the Mac sleeps:** back to Idle without a capture.
- **The chosen window closed meanwhile:** its area is cut from the frozen picture instead.
- **The folder is gone or the disk is full:** the picture goes to the clipboard, and the line says so.
- **Shortcut pressed again while choosing:** nothing. **The switcher's shortcut:** the capture ends and the switcher opens.

## Surface
**Overlay**, one per display, over the menu bar and the Dock:
- Clear at first, so that a quick hand drags a selection and not something in the app below. It takes the pointer at once, and the keyboard only with the picture, so that open menus are not disturbed before they are captured.
- Then the frozen picture at its exact size, black at 25% over it. The dimming is the sign that the screen stands still.
- Selection: no dimming inside. Edge 1 pt white with a hairline of black outside, so that it shows on any content.
- Size: capsule in `badgeFill` with white 11 pt medium monospaced digits, `space.sm` below the lower right corner of the selection; above it when there is no room below, inside when there is none at all. Reads "640 × 400", in points as in macOS.
- Window: `selectionFill` over its whole frame and `selectionRing` on its edge, even where another window covers it. No dimming inside. Size as above.
- Pointer: crosshair for an area, arrow for a window.
- A selection stays on the display it began on.

**Confirmation**, in the lower right corner of the display that was captured, `space.lg` from the edges of its visible area:
- HUD background, `radius.tile`, padding `space.sm`. Picture scaled to fit 200 × 120 pt, never enlarged, `radius.thumb`, hairline outline. One line below, `type.tileTitle`.
- The pointer goes through it. It becomes something to click in `capture-thumbnail`.
- Problem: the same box without the picture, a red `exclamationmark.triangle.fill` and up to two lines, 280 pt wide.

**Settings:** a page "Capture" under "Screenshots" in the sidebar, symbol `camera.viewfinder`.

| Group | Row | Control |
|---|---|---|
| Shortcuts | Capture area | Shortcut field, ↺ or ✕ |
| | Capture full screen | Shortcut field, ↺ or ✕ |
| After capturing | Captures are | Menu: Copied / Saved / Copied and saved |
| | Folder | Name of the folder, "Choose…"; only while captures are saved |

Appearances: the overlay is the same in light and dark, as it lies on the user's own screen. Reduce Transparency: opaque confirmation. Increase Contrast: selection edge 2 pt, ring 3 pt.

Tokens added to the design system: `captureDim` (black 25%), `captureEdge` (white), `captureEdgeOutline` (black), `Motion.confirmation` 2 s, `Motion.problem` 5 s; pattern "Capture overlay".

## Input
| Input | Result |
|---|---|
| ⌘⇧2 | Choose an area |
| ⌘⇧1 | Capture the display the pointer is on |
| Drag | Select; release captures |
| Space | Between area and window; nothing while dragging |
| Click | Capture the window under the pointer, when choosing a window |
| Escape, right-click | One step back: ends the drag, otherwise the capture |

Unhandled keys are swallowed while choosing: typed text must not land in an app whose picture stands still.

## Motion
None. The confirmation appears and goes without a fade.

## Copy
| Where | Text |
|---|---|
| Menu | Capture Area · Capture Full Screen |
| Confirmation | Copied · Saved to Screenshots · Copied and saved to Screenshots (the folder's name) |
| Problem, capture | The screen could not be captured. Check Screen Recording under Permissions… in the menu. |
| Problem, saving only | Could not save to Screenshots. Copied instead. |
| Problem, saving after copying | Copied, but could not save to Screenshots. |
| Problem, copying | The capture could not be copied. Try again. · Saved to Screenshots, but could not copy. |
| Problem, neither | The capture could be neither saved nor copied. |
| Setup window, Screen Recording | Needed for screenshots, and for pictures of each window in the switcher. Switching works without it. |
| Settings, permission missing | Screenshots are off until Screen Recording is allowed. (button "Permissions…") |
| Menu status line | ⇧⌘2 is not available |
| Refused shortcut | macOS uses ⇧⌘4 itself. Switch it off in System Settings > Keyboard > Keyboard Shortcuts > Screenshots, or choose another. |
| File name | Screenshot 2026-12-14 at 14.41.37.png |
| VoiceOver, overlay | Capture area. Drag to select, Space to choose a window, Escape to cancel. |

## Budgets
| Interaction | Target | Measured by |
|---|---|---|
| Shortcut → crosshair, and clicks are ours | ≤ 16 ms | `capture.ready` |
| Shortcut → frozen picture on screen, one display | ≤ 150 ms; aim for 80 | `capture.summon` |
| Pointer move → selection drawn | ≤ 8 ms on the main thread | `capture.drag` |
| Release → overlay gone | ≤ 16 ms | `capture.dismiss` |
| Release → on the clipboard, full built-in display | ≤ 300 ms | `capture.deliver` |

## Alternatives considered
- **Choosing on the live screen** — appears sooner, but menus and tooltips change, and the magnifier, colours and measuring of later steps need a still picture.
- **No dimming, as in macOS** — leaves no sign that the screen stands still, and a frozen video looks like a hang.
- **Adjusting the selection before capturing** — an extra confirmation on every capture. Comes as an option in `capture-precision`.
- **Saving as well by default** — fills a folder nobody asked for. Pasting is the common case.
- **⌘⇧3 and ⌘⇧4 as defaults** — macOS owns them; taking them over safely is `capture-shortcuts`.
- **Window shadows** — macOS includes them, which puts a wide margin around every picture. Left out, without a setting, until someone misses them.
- **The shutter sound** — Quiet: the picture in the corner says the same.
