# Screen capture

How to take screenshots with AraUtils. What comes next is in the [screen capture roadmap](screen-capture-roadmap.md).

Capturing needs the **Screen Recording** permission, and nothing else. Without it a capture shortcut opens the setup window, where it can be allowed.

## Keys

| Keys | Action |
|---|---|
| ⇧⌘2 | Capture an area: the screen stands still, drag over what you want, let go |
| ⇧⌘1 | Capture the whole display the pointer is on, at once |
| Space while choosing | Choose a window instead, and click it; Space again goes back to an area |
| Escape or right-click | End the drag, or the capture |

Both captures are also in the menu bar menu. Pressing the button before the screen has dimmed starts the selection where you pressed. A selection stays on the display it began on, and a click or a selection under 4 points captures nothing.

A window is captured by itself, without its shadow and without what covers it. If it closed meanwhile, its place is taken from the frozen screen.

Choosing ends without a capture when a display is connected or disconnected, the desktop changes, the Mac sleeps or locks, another app takes the keyboard, or the window switcher opens.

## Where captures go

At first captures are only **copied**: paste them anywhere, at the size you saw them. In the settings, under Screenshots → Capture, they can be **saved** instead, or **copied and saved**.

Saved captures are PNG files named like `Screenshot 2026-12-14 at 14.41.37.png`, in Screenshots inside your Pictures folder unless you choose another. Nothing is ever replaced: a second capture in the same second ends in "(2)". If saving fails, for example because the folder's disk is not connected, the capture is copied instead and the corner says so.

After each capture a small picture appears in the lower right corner for two seconds, saying where it went. It takes no clicks.

Captures stay on your Mac. AraUtils keeps no copy beyond the clipboard and the folder you chose.

## Shortcuts

Both shortcuts can be changed, removed and restored in the settings. ⇧ is allowed. macOS keeps ⇧⌘3, ⇧⌘4 and ⇧⌘5 for its own screenshots; to use one of them for AraUtils, switch it off first in System Settings → Keyboard → Keyboard Shortcuts → Screenshots. A shortcut cannot be one the window switcher uses, nor its ⇧ variant, which steps backwards there.

Another screenshot app with the same shortcut, such as Shottr with ⇧⌘2, may react at the same time. Change one of them.
