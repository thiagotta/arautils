# Window layout

How to arrange windows with the keyboard, or by dragging them. What is done and what comes next is in the [roadmap](roadmap.md).

Hold the layout keys, ⌃⌥ unless you chose others, and press an arrow. It works like Win + arrow keys in Windows: the arrow decides, and pressing again goes further.

## Keys

| Keys | On a free or filled window | On a half | On a quarter |
|---|---|---|---|
| ⌃⌥← / ⌃⌥→ | Left or right half | Same side: on to the other half of the next screen that way. Other side: back to before | Same side: on to the next screen, same row. Other side: the other quarter of its row |
| ⌃⌥↑ | Fill the screen (nothing more if filled) | Top quarter | From the top: fill. From the bottom: the half |
| ⌃⌥↓ | Filled: back to before. Free: minimize | Bottom quarter | From the top: the half. From the bottom: minimize |
| ⌃⌥⇧ + arrow | To the screen in that direction, keeping its place | | |

- **The screen** is its usable part: below the menu bar and beside the Dock. Halves and quarters meet exactly, with no gaps.
- **On to the next screen.** The screens count from left to right, and after the last one comes the first. With one screen, the left half goes on to the right half. Pressing ← over and over walks a window across all screens, as in Windows: left half, right half of the screen on the left, its old size there, its left half, and so on.
- **Back to before** is the size and place the window had before you first arranged it, kept until it closes or AraUtils quits. On another screen it keeps its size and its place relative to that screen. A window arranged before AraUtils started goes to the middle, at two thirds of the screen.
- **To another screen** with ⇧: a half stays a half and a filled window stays filled. A free window keeps its place and size relative to the screen. With no screen that way, you hear the alert sound.
- **Where a window is** is read again at every press. A window you moved by hand counts as free. A terminal that stops a few points short of its half still counts as on its half.
- **Quick presses** add up: each goes on from where the last one was taking the window.
- **Holding a key** takes one step, not several.

## Dragging

Hold **⇧ while dragging a window** by its title bar. Where the pointer is on its screen decides where the window goes, and a blue frame shows it:

| Pointer in | Window goes to |
|---|---|
| a corner (the outer fifth across and down) | that quarter |
| the left or right fifth | that half |
| the top fifth | the whole screen |
| anywhere else | nowhere: no frame, the window stays where you drop it |

Let go of the button to arrange it; let go of ⇧ first to drop it as usual. It works on every screen, also at an edge two screens share, where macOS's own tiling cannot. The frames are those of the keys, and the keys' way back to before (the opposite arrow from a half) returns the window to where it was before you dragged it.

⇧ is used because macOS keeps ⌥-dragging for its own tiling and ⌃ makes a click a right-click. A ⇧-drag that does not move a window, such as selecting text, shows nothing. Turn the drop zones off in Window Layout › Keyboard › Dragging. They need what the keys need: the Accessibility permission and window switching on.

## In the switcher

While the switcher is open, the same keys arrange the selected window: hold ⌥ and press ⌃ with an arrow. The ring turns grey, and releasing ⌥ leaves you where you were, as after the other actions. A ⇧ pressed while ⌃ is down belongs to the layout key and does not step back.

## When nothing happens

You hear the alert sound when:
- no window is in front;
- the window is in full screen or minimised;
- the selection in the switcher is an app without windows;
- the app ignores the request.

Some windows have a fixed size, such as AraUtils' settings. They move without changing size, against the outer edge of their half or quarter. A window that cannot get as small as its half stays against that edge and does not spill onto the next screen.

A window of a hidden app, arranged from the switcher, moves but stays hidden. Pressing ⌃⌥↓ once too often after going back minimises the window; click it in the Dock to bring it back.

## Settings

Window Layout › Keyboard:
- **Choose the keys:** click the field, hold the keys and press any arrow.
- **Rules for the keys:**
  - At least two of ⌃, ⌥ and ⌘, since with one the arrows move the text cursor or switch desktops.
  - No ⇧, which moves windows to another screen.
  - Not the keys a switcher shortcut holds, since the switcher moves between rows with them.
- **Turn it off or back:** ↺ goes back to ⌃⌥, ✕ turns arranging with the keyboard off.
- **Keys another app holds:** if another app already uses some of the keys, for example another window manager, the page names them. The rest keep working.

The keys need the Accessibility permission and work while window switching is on. They are let go while you record a shortcut and in apps for which you turned shortcuts off (Window Switcher › Exceptions).
