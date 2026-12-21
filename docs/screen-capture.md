# Screen capture

How to take screenshots with AraUtils. What comes next is in the [screen capture roadmap](screen-capture-roadmap.md).

Capturing needs the **Screen Recording** permission, and nothing else. Without it a capture shortcut opens the setup window, where it can be allowed.

## Keys

| Keys | Action |
|---|---|
| ⇧⌘2 | Capture an area: the screen stands still, drag over what you want, let go |
| ⇧⌘1 | Capture the whole display the pointer is on, at once |
| ⌃⇧⌘2 | Capture text: choose an area as above, and the text in it is copied |
| Space while choosing | Choose a window instead, and click it or press Return; Space again goes back to an area |
| Escape or right-click | End the drag or the adjusting, or the capture |

## Precise selections

While you choose an area, a magnifier beside the pointer shows the pixels under it, eight points each, with the one under the pointer framed. It can be switched off in the settings, under Screenshots → Capture.

| Keys | While | Action |
|---|---|---|
| ← → ↑ ↓ | Choosing or dragging | Move the pointer by one pixel; with ⇧ by ten |
| Return | Choosing | Begin a selection where the pointer is; Return again ends it |
| Space held | Dragging | Move the whole selection instead of resizing it |
| ⇧ held | Dragging | Square |
| ⌥ held | Dragging | From the centre: where you began is the middle |

So an area can be chosen with the keyboard alone: arrow keys to one corner, Return, arrow keys to the other, Return. Both corner pixels are in it. ⇧ and ⌥ differ from macOS' own screenshots, where ⇧ fixes one side.

**Adjust before capturing**, off at first, keeps the selection after you let go, with handles:

| Keys or pointer | Action |
|---|---|
| ← → ↑ ↓ | Move it by one pixel; with ⇧ by ten |
| ⌥ ← → ↑ ↓ | Move its right or lower edge |
| Drag a handle, or inside | Resize, or move |
| Drag outside | Start a new one |
| Return, Enter, double-click inside | Capture |

**Capture Previous Area**, in the menu and with a shortcut of your choice, takes the last area captured again at once, without the overlay. It is remembered across restarts, as a position and size only. If its display is no longer connected, the same place on the display under the pointer is used when it fits there.

Both captures are also in the menu bar menu. Pressing the button before the screen has dimmed starts the selection where you pressed. A selection stays on the display it began on, and a click or a selection under 4 points captures nothing.

A window is captured by itself, without its shadow and without what covers it. If it closed meanwhile, its place is taken from the frozen screen.

Choosing ends without a capture when a display is connected or disconnected, the desktop changes, the Mac sleeps or locks, another app takes the keyboard, or the window switcher opens.

## Capturing text

**Capture Text** (⌃⇧⌘2, or in the menu) works like capturing an area, with the magnifier, keys and Space for a window. When you let go, the text in what you chose is copied as plain text, one line per line on screen, top to bottom. The corner says how many lines.

If there is a QR code or another code with text in it, what the code says is copied instead of the words around it, one code per line, and the corner shows it. If nothing can be read, the corner says "No text found in this area." and the clipboard keeps what it had.

Text is read on your Mac by macOS (Vision). Nothing is sent anywhere, no file is written, and the picture is not copied, whatever is chosen under "Captures are". Text in two columns side by side comes out row by row; choose one column to read it alone. Capturing text does not change the previous area.

## Where captures go

At first captures are only **copied**: paste them anywhere, at the size you saw them. In the settings, under Screenshots → Capture, they can be **saved** instead, or **copied and saved**.

Saved captures are PNG files named like `Screenshot 2026-12-14 at 14.41.37.png`, in Screenshots inside your Pictures folder unless you choose another. Nothing is ever replaced: a second capture in the same second ends in "(2)". If saving fails, for example because the folder's disk is not connected, the capture is copied instead and the corner says so.

After each capture a small picture appears in the lower right corner for five seconds, saying where it went. It stays while the pointer is on it, and goes two seconds after the pointer leaves.

With the pointer on it, buttons replace its line:

| Button | When | Does |
|---|---|---|
| Copy | the capture was only saved | puts it on the clipboard |
| Save | it has no file yet | saves it as a capture would be, in the chosen folder |
| Show in Finder | it has a file | shows the file selected (its folder, if the file was moved) |
| Delete | always | moves its file to the Trash, and empties the clipboard if it still holds this capture and nothing copied since |
| Close | always | takes the picture away |

Drag the picture into any app or folder to put the capture there: it arrives as a PNG file named like a saved capture, or as a picture where an app takes only pictures. A capture that was not saved is written only where you drop it. Escape while dragging cancels.

The picture never takes the keyboard, and the app you were in stays active; clicking a button does not change that. A capture's picture goes at once when you start the next one. Problems show without a picture and take no clicks.

Captures stay on your Mac. AraUtils keeps no copy beyond the clipboard and the folder you chose; the one behind the picture in the corner is held in memory only while the picture is there.

## Shortcuts

The shortcuts are on their own page, Screenshots → Shortcuts. Capture area, Capture full screen and Capture text can be changed, removed and restored; Capture previous area has none until you choose one. ⇧ is allowed. macOS keeps ⇧⌘3, ⇧⌘4 and ⇧⌘5 for its own screenshots; to use one of them for AraUtils, switch it off first in System Settings → Keyboard → Keyboard Shortcuts → Screenshots. A shortcut cannot be one the window switcher uses, nor its ⇧ variant, which steps backwards there.

Another screenshot app with the same shortcut, such as Shottr with ⇧⌘2, may react at the same time. Change one of them.
