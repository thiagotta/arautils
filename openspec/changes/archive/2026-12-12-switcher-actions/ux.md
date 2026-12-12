# UX: Act on windows from the switcher

## Job
Someone with too many windows wants to clear a few away without leaving what they are doing.

## Moments that matter
1. **The key does what it says,** to the window with the ring and no other.
2. **Nothing comes back.** A window that was just minimised stays minimised after releasing ⌥.
3. **Going on.** Several windows can be dealt with in one go.

## Flow
| State | Ring | Releasing ⌥ |
|---|---|---|
| Selection chosen (as today) | Accent | Switches to it |
| After an action | Grey | Closes the switcher, focus stays where it was |
| After moving the selection, or the action failing | Accent | Switches to it |

An action works only once the panel is visible; before that its key does nothing.

| Action | Result in the panel |
|---|---|
| Close | The tile goes when the window has closed. The next window takes the ring, grey |
| Minimise, full screen, hide | The tile stays; its badge changes |
| Quit | All tiles of the app go when it has quit |

Unhappy paths
- **Unsaved changes:** the app asks in its own window. The tile is still there after a second, so the ring turns back to the accent colour and releasing ⌥ goes to the question. Quitting waits three seconds. If ⌥ was released earlier, the app's question waits in its window, as after clicking its red button in the background.
- **Not possible** (no close button, full screen not supported, minimising a full-screen window, quitting Finder): the system alert sound, ring back to accent.
- **Last window closed:** "No windows open", as today.
- **App does not answer:** nothing changes, and the switcher stays usable.

## Surface
- **Hover controls:** three 18 pt circles, 4 pt apart, in the slot's top-leading corner in place of the state badge: close, minimise, full screen. System red, yellow and green with dark symbols, in the order and colours of a window's own buttons. Symbols: `xmark`, `minus` (`plus` to restore), `arrow.up.left.and.arrow.down.right` (inward arrows to leave).
- They appear only on the tile the pointer is moved onto, and go when the pointer leaves it or the keyboard moves the selection.
- If the desktop label does not fit beside them, it makes way while they are shown.
- **Grey selection:** ring in secondary label colour, fill in label colour at 10%.

## Input
| Key with ⌥ held | Action |
|---|---|
| W | Close window, as its red button does, including its tabs |
| M | Minimise or restore |
| F | Full screen on or off |
| H | Hide or show app |
| Q | Quit app |

Letters follow the keyboard layout, so on AZERTY the key labelled W closes. No repeat while held: one press, one window. Pressing the key again while the same window is still closing does nothing. Shift and ⌘ make no difference; without that, ⌘W out of habit would reach the app in front as ⌥⌘W and close all its windows.

After the selected window goes, keys are ignored for 0.3 s and clicks for a double click, so an impatient second press cannot hit the neighbour. Moving the selection ends the wait for keys.

Pointer: a button acts on release over the same button. Middle click closes. Buttons never switch.

VoiceOver: all five are custom actions on the tile.

## Motion
None.

## Copy
Setup window when ready: "Hold ⌥ and press ⇥ to switch windows. While the switcher is open, W closes a window, M minimizes it, F makes it full screen, H hides its app and Q quits it."
Custom actions: Close, Minimize / Restore, Enter Full Screen / Exit Full Screen, Hide App / Show App, Quit App.

## Budgets
| Interaction | Target | Measured by |
|---|---|---|
| Key → grey ring | ≤ 2 frames | `switcher.action` |
| Window closed → tile gone | ≤ 300 ms | live |
| Summon | ≤ 1 ms more for 20 more session keys (measured: 0.7 ms to register all 30) | `switcher.trigger` |

## Alternatives considered
- **Release always switches** — un-minimises what was just minimised, and closing B from A would land the user in C.
- **Close the switcher after each action** — makes clearing several windows slow.
- **Ask before quitting** — apps already ask about unsaved work; ⌘⇥ Q does not ask either.
- **Hide and quit buttons on the tile** — five small targets on a small tile. The pointer has the Dock for apps.
