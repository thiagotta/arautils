# Window switcher

How to use the switcher. What is done and what comes next is in the [roadmap](roadmap.md).

## Keys

| Keys | Action |
|---|---|
| ⌥⇥ | Switch to the previous window (tap), or open the switcher (hold ⌥) |
| ⇥ / → while holding ⌥ | Next window |
| ⇧ / ⇧⇥ / ← while holding ⌥ | Previous window |
| ↑ / ↓ while holding ⌥ | Move between rows |
| Release ⌥ | Switch to the selected window |
| Escape | Cancel |
| W, M, F while holding ⌥ | Close (with its tabs), minimise or make full screen the selected window |
| H, Q while holding ⌥ | Hide or quit its app |
| S while holding ⌥ | [Search](#search) |
| ⌃ + arrow while holding ⌥ | Arrange the selected window: a half, a quarter, the whole screen; with ⇧ another screen ([window layout](window-layout.md)) |

After an action the ring is grey, and releasing ⌥ leaves you where you were.

## Badges and apps without windows

The red badge an app has in the Dock is shown on the first of its tiles. Which apps have one is up to macOS: System Settings → Notifications.

Apps that run without a window are found by a search. To see them at the end of the switcher as well, switch on "Apps without windows" in the settings. Choosing one does what a click in the Dock does: the app comes forward and usually opens a window. Close, minimise and full screen do nothing there but beep.

## Search

Press S in the open switcher, or choose Search Windows… in the menu bar menu. You can let go of ⌥ and type.

- Every word you type has to be in a window's title or app name. Initials work too: `gc` finds Google Chrome.
- Apps that run without a window come after the windows.
- **Browser tabs** are listed below the windows, found by title or address. Safari, Chrome, Brave, Edge, Vivaldi, Opera and Chromium share theirs; Firefox does not.
- Return goes to the selected result, ↑ ↓ ⇥ move between results, Escape closes.

The first time, a line below the results says whose tabs are missing. Click Allow… there, and macOS asks once per browser. The tabs are read when you start a search and forgotten when it ends; they are not saved or sent anywhere. Tabs of private windows are found as well.

## Pointer

Click a window to switch to it, use the buttons on its tile, or middle-click to close it. Click outside the switcher to dismiss it.

## Dragging

- **To another window:** start dragging, hold ⌥ and press ⇥, point at the window and let go of ⌥. The window comes forward and you can drop in it. Escape closes the switcher and cancels the drag; after you let go of ⌥, Escape still cancels it and brings back the window you dragged from.
- **To open files in an app:** drop them on one of its tiles, where the pointer has a +. Nothing is moved or copied. AraUtils goes by the ends of the names, such as `.png`; files without one cannot be dropped there.

## Settings

Open them from the menu bar icon, or by opening AraUtils again. The sidebar has General, for starting at login and the menu bar icon, and four pages for the switcher: Shortcuts, Windows (which ones, their size and the delay), Search (browser tabs) and Exceptions (for single apps).

While a window of AraUtils is open, AraUtils is in the Dock, and its window is listed in the switcher like any other. When you have allowed something in System Settings, the window comes back by itself.

Two more shortcuts can be added: one for the windows of the active app and one for the windows on the screen you are working on. ⌘⇥ can be used as well: AraUtils then replaces the macOS app switcher while it runs, and gives it back when it ends, even after a crash.

## Permissions

- **Accessibility** (required): to see and focus windows. AraUtils asks on first launch and starts working as soon as you allow it.
- **Screen Recording** (optional): to show pictures of the windows. Without it you see app icons. It takes effect when AraUtils restarts, which it offers to do.
- **Automation** (optional, per browser): to find tabs and switch to them. On the Search page of the settings you see which browsers are allowed. macOS can only ask while the browser is open.
