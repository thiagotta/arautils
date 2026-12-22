# Core journeys

Walk these as a user. *Caught* notes record real failures; keep them, they are why the step exists.

## 1. First setup
1. Open AraUtils with no permissions. → Setup window in front, "Window switching is off", crossed-out menu bar icon.
2. Click Allow… for Accessibility. → One system prompt, naming **AraUtils**, with nothing covering it. *Caught: the prompt named Claude, because the app had been started from its shell. Caught: System Settings opened on top of the prompt.*
3. Switch it on. → Check mark and "AraUtils is ready" within two seconds, no restart. *Caught: System Settings showed it on, but the entry belonged to an earlier signature and did not apply.*
4. Same for Screen Recording. → Check mark within two seconds, then Restart works and pictures appear. *Caught: no check mark ever appeared.*
5. Choose "Quit & Reopen" in System Settings instead of Restart. → AraUtils comes back by itself with the setup window. *Caught: it quit and stayed closed.*
6. Read the window as a newcomer. → Every button, colour and word has an obvious reason. *Caught: one button blue, one grey; "Optional" contradicted the need for window pictures.*

## 2. Basic switch
1. Two windows of different apps. Tap ⌥⇥ quickly. → The other window has focus, nothing flashed. Type a letter: it lands there.
2. Tap again. → Back to the first.
3. Hold ⌥, press ⇥ several times, release. → The selected window gets focus, and only that one came forward.
4. Open, then Escape. → Nothing changed.
5. Hold ⇥. → Moves on at the keyboard's repeat rate, and stops on release.

## 3. The list is right
1. Count real windows, then compare. → None missing, none invented. Closed windows that apps keep in memory must not appear.
2. Open, close, minimise, hide, rename and quit. → The next summon is right.
3. Order is most recent first, also after clicking windows directly and using ⌘⇥.

## 4. Other desktops and full screen
1. A window on Desktop 2, summon from Desktop 1. → Listed, in its recency place, labelled "Desktop 2".
2. Choose it. → The desktop slides and *that* window has focus, also when its app has another window here.
3. The same with a full-screen window, and back.
4. Two displays. → Labels match Mission Control.

## 5. Pointer
1. Open over a resting pointer. → The selection does not jump.
2. Hover, click a tile, click outside.

## 6. Living with it
0. `scripts/run.sh` while an older copy runs. → The old one is gone and the script names this build. *Caught: it said "AraUtils is running" while the old copy stayed, so the user judged old code.*
1. Rebuild (debug, then release). → No new permission prompts and no keychain dialog. *Caught: both happened.*
2. Sleep and wake, unlock. → Works on the first try.
3. Open AraUtils again while it runs. → The settings window answers; the setup window if switching is off. *Caught: nothing happened.*
4. Revoke Accessibility while running. → The icon is crossed out and ⌥⇥ goes back to other apps.
5. Quit. → No process or shortcut left behind.

## Settings

1. Click the shortcut field, press ⌃⇥, let go. → ⌃⇥ opens the switcher, releasing ⌃ switches, ⌥⇥ reaches the app in front. The arrow button brings ⌥⇥ back.
2. Record ⌘Space, ⌘C, ⌥W, plain F5, ⌥⇧⇥. → Each is refused with its own reason, and macOS does nothing meanwhile.
3. Start recording, then leave in each way: Escape, a click, another app, ⌘W. → The old shortcut works again, and so do ⌘⇥ and ⌘Space.
4. Switch each "Windows to Show" off and open the switcher. → Those windows are gone, the rest keep their order.
5. Hide the icon, quit, open AraUtils. → The settings window appears.
6. Start at login on, log out and in. → AraUtils runs and shows no window.

## Shortcuts of macOS

After each of these, ⌘⇥ must open the macOS app switcher again.

1. Record ⌘⇥ for all windows. → AraUtils opens with it and the macOS app switcher does not; Escape, ⌘M, ⌘W and ⌘Q act on the switcher. The ↺ button gives ⌘⇥ back.
2. With ⌘⇥ recorded: quit AraUtils; force quit it in Activity Monitor; switch Accessibility off.
3. Rebuild and relaunch with ⌘⇥ recorded. → It works in the new copy.

## More shortcuts and exceptions

1. Add a shortcut for the active app, press it in an app with three windows and in one with one window. → Only that app's windows; nothing changes with one.
2. With two displays, use the one for this screen on each.
3. Leave an app's windows out, then turn shortcuts off in it instead. → Its windows go; then the shortcuts reach that app, the menu says so, and they work again in the next app.

## Search

1. In a text editor, hold ⌥, press ⇥ and S, let go, type. → The field appears, no tile moves, and every letter is in the field, none in the editor.
2. Type quickly with ⌥ still down. → Plain letters.
3. Return on a window, then type. → It has the focus. Again with Escape, with a click outside and with ⌘⇥: the editor has the keyboard, at the same place.
4. Type half a browser tab's title, then part of its address. → The tab is found; Return shows that tab in that window. With two browser windows, a minimised one and one on another desktop.
5. Search with a browser never allowed. → The note, one prompt naming AraUtils after Allow…, then its tabs. Refuse: no note any more, and the settings say so.
6. ⌘Q, ⌘W, ⌘A, ⌘V while searching. → Nothing closes; the last two edit.
7. An input method (Japanese, or ´ then e). → Return and arrows belong to it while it is composing.
8. Switch windows without searching, then read the log. → No browser was asked.

## Own windows

1. Open the settings. → Dock icon and menu bar of AraUtils. Close them. → Both go, the app before has the keyboard, and ⌥⇥ works.
2. Open them, click another app's window over them. → Dock icon, ⌘⇥ and ⌥⇥ each bring them back, at the same page. *Caught: nothing did, and the user had to open them again from the menu bar.*
3. Allow a browser, then something refused in System Settings. → The settings come back with the new state. Close them first: nothing appears.
4. Hide AraUtils (⌘H), then ⌥⇥. → The switcher appears.
5. Every page on the smallest display. → No scrolling with ordinary settings. *Caught: one page of five sections.*
6. Search with the settings open behind another app. → Typing and the way back work as without them.

## Badges, apps and dragging

1. An unread message with two windows of the mail app. → Its first tile has the number the Dock has, the second none. Read it: gone the next time.
2. Close the last window of an app that keeps running, search for it, Return. → It comes forward with a window. With the setting on, it is at the end of the list, also when the app in front has no window.
3. A Finder window with three tabs: change the tab, minimise it, hide the Finder. → One tile each time, with the title of the front tab. *Caught: three while minimised.*
4. Drag a file, hold ⌥, press ⇥, point at a window, also at its icon, let go of ⌥, drop. → The selection follows, it lands in that window. Again with Escape and ⌥ still held: the switcher goes and the drag is cancelled. Again, let go of ⌥ over another app and press Escape: the drag is cancelled, its window in front. *Caught: Escape did not reach the drag, neither in the switcher nor after it; icons interrupted it.*
5. After each of these, the switcher is gone. *Caught: twice it stayed, with grey tiles.*
6. Drop a picture on a tile of Preview, then on one of Calculator. → It opens; nothing happens.

## Window layout

1. A text editor in front, ⌃⌥←. → Its window on the left half, the text cursor not moved, the editor still has the keyboard.
2. ⌃⌥↑ ⌃⌥↑ ⌃⌥↓. → Top-left quarter, then the whole screen below the menu bar and beside the Dock, then back where it was.
3. With two screens side by side: ⌃⌥→ ⌃⌥→ ⌃⌥→. → Right half, left half of the other screen, then its old size there. Also when the screens are of different sizes, and one stands above the other.
4. Hold ⌥, ⇥, then ⌃→ on a selected window that is not in front; let go of ⌥. → That window moved, the one in front still in front. Again with ⇧: ⌃ first, then ⇧ and →. → The selection does not step back.
5. Another window manager running with ⌃⌥ + arrows (Rectangle). → The Keyboard page names the keys it holds; the rest work.
6. A remote desktop app set to "Turn shortcuts off" in front, ⌃⌥←. → The key reaches it.
7. Full-screen window, ⌃⌥←. → Alert sound, nothing moves.
8. Drag a window by its title bar, press ⇧, move to the left edge, a corner, the top, the middle; let go in a corner. → A blue frame for the half, the quarter, the whole screen, none in the middle; the window takes the quarter. ⌃⌥ with the opposite arrow from a half brings back where it was before the drag.
9. ⇧-drag to select text in a document; drag a window without ⇧ to a screen's edge. → No frame; only macOS's own behaviour.

## Screen capture

1. ⇧⌘2 in another app, drag, let go, paste into Preview. → Same pixels at the size you saw; the app stays in front, its menu bar too.
2. ⇧⌘2, Space, click a window that is half covered. → Only that window, whole, no shadow.
3. ⇧⌘1. → The display the pointer is on, at once; the picture in the corner for two seconds.
4. Two captures within two seconds. → The first confirmation is not in the second capture.
5. ⇧⌘2 and watch the pointer. → A crosshair while choosing an area, an arrow after Space. *Caught: it stayed an arrow, because macOS ignores the pointer of an app that is not active.*
6. ⇧⌘2, then Escape; again, and press keys or ⌘Q. → Nothing reaches the app below; Escape leaves.
7. Saving to a folder on a disk that is then ejected. → Copied instead, and the corner says so.
8. ⇧⌘2, move slowly near each screen edge. → The magnifier shows sharp pixels, the framed one under the pointer, and flips sides; it is not in the capture. *Caught: smoothed, wrong pixels.*
9. ⇧⌘2 without the mouse: arrows, Return, arrows, Return. → Both corner pixels are in the capture. On Retina the pointer moves every second press; the size moves every press.
10. While dragging hold Space, then ⇧, then ⌥. → Moves, square, from the centre; letting go of each returns to resizing.
11. With "Adjust before capturing": drag, let go, drag a handle, ⌥→, Return. → Handles, the edge moves, Return captures; Escape goes back to choosing.
12. Capture Previous Area from the menu, then after restarting AraUtils. → The same area, at once, no overlay. Dimmed in the menu before the first capture.
13. Every settings page of Screenshots on the smallest display. → No scrolling. *Caught: the Capture page scrolled once the precision rows came.*
14. Capture, point at the picture in the corner, wait ten seconds, Save, Show in Finder. → It stays while pointed at; the file is written and shown; the app you were in stays active.
15. Capture, drag the picture into Finder, then another into Messages, then cancel one with Escape after a few seconds. → A file named like a capture; the picture; nothing, and the picture still there. *Caught: it timed out during the drag.*
16. Capture, drag the picture, press ⌥⇥, point at a window, let go of ⌥, drop. → The switcher appears over the drag and the picture lands in that window. *Caught: AraUtils' own drag swallowed its shortcuts.*
17. Live checks that drag: every drag that should come to nothing is let go over the check's own window. *Caught: test pictures landed in the user's open app.*
18. Capture text over a picture of text, a paused video and a QR code, with the user's own shortcut and from the menu. → The text line for line; the code's content; the corner says which. Over a plain area: "No text found", clipboard unchanged.
19. Before handing steps to the user, read their stored shortcuts (`defaults read app.arautils.AraUtils`). *Caught: steps named defaults the user had replaced.*
20. Pin a capture, click it, press ⌘C, Escape. → The capture on the clipboard; the pin gone; the app in front stays in front. Live checks send these keys to AraUtils' own process only. *Caught: posted system-wide, Escape went to the app in front.*
21. Run the full capture live check, then the pin check alone: the same results. Checks post events from a private source with their own flags. *Caught: ⌃⌥⌘ left in the shared state turned clicks into right-clicks.*
22. Click the picture, circle something with the pen, ⇧-underline, add a cover over text, ⌘Z, ⇧⌘Z, ⌘↩, paste. → The marks, nothing readable under the cover; the corner shows the result.
23. In the editor, draw, then ⌘W. → It asks; Cancel keeps the marks; Don't Copy closes.
24. In the editor, draw a pen line past the picture's edge, ⌘Z, again, ⌘↩, paste. → The picture grows with a checkerboard; ⌘Z takes line and room; the pasted room is clear.
25. In the editor press H, highlight a line of text; N and click three times; S round one area; X over a name; ⌘↩, paste. → Text readable under the band; discs 1, 2, 3; the rest dimmed but the marks bright; blocks where the name was.
26. Hold the Box button and choose Oval; press R, then O. → The button shows the tool chosen last each time.
