# Design

## Context
`kAXWindows` returns only windows on the current Space. The WindowServer knows every window but not which are real, or their titles. Measured on macOS 26.6: `CGSCopyWindowsWithOptionsAndTags` with option 2 returns exactly the ordered-in windows of a Space in about 0.1 ms. Option 7 adds windows that are closed but still in memory, which apps such as WhatsApp and VS Code keep.

## Decisions

**1. Census.** `SpaceService.census()` reads the Spaces (`CGSCopyManagedDisplaySpaces`), each Space's windows with options 2 and 7, and the owner of every window from the public window list. The result is a pure `WindowCensus`. It runs on the scan queue. Scans requested at the same moment share one census, and a scan never uses one taken before it was requested: an older one could still contain a window that has just closed.

**2. Two sources, one verdict.** Accessibility decides what is a real window; the census decides what exists elsewhere. `WindowReconciler` (pure, tested) takes the ids an app listed, the ids already known, and the census, and says which others to look up. Visible elsewhere → look up. Known, still in memory, not visible → look up, and keep only if minimised or its app is hidden; otherwise it was closed. A window that is still visible elsewhere but got no answer keeps its old entry and never creates a new one. A missing window on a Space that is showing has closed, because its app would have listed it.

**3. Elements for windows elsewhere.** In order: the element remembered from when the window was on the current Space (elements outlive Space changes); the app's focused and main windows, which are not limited to the current Space; then `_AXUIElementCreateWithRemoteToken`, trying element ids under a 100 ms budget per scan and at most three times per window. The token layout is the one used by the MIT-licensed yabai.

**4. Labels from layout, not from windows.** Windows store the Space ids they belong to; the catalog holds the Space layout. Switching Space changes one value and every label follows. Desktops are numbered across displays in the order macOS reports, and full-screen Spaces are not numbered.

**5. Focus repair.** `_SLPSSetFrontProcessWithOptions` with the window id also switches Space, but macOS may then focus the app's most recent window there. Whether the target is elsewhere is asked again at the moment of the commit, because the catalog can be behind. Focus is then checked 0.5 s and 1.2 s after the commit. `FocusRepair` (pure, tested over time) repeats the request only until the chosen window has had focus once. It also stops if the user clicks, if a third app comes forward, or if the app left behind is in front again after the target app was. A newer commit cancels it. Checks run apart from the queue that switches windows, so a hung app does not delay the next switch.

**6. Resync.** A forced refresh on active-Space change, display change, wake and unlock, repeated 2 s later for wake and unlock because apps answer late. Scans are timed by `EarliestTimer`: an urgent request overtakes a waiting slow one.

**7. Failed census.** Taken twice before giving up. If it still fails, the app's other windows are kept as they are and the scan is retried. Only a macOS without the private functions falls back to the current Space.

**8. Focus belongs to what is showing.** On an empty desktop the front app still names its window on the desktop that was left. Focus reports for windows elsewhere are ignored, and leaving a Space clears the focused window, so the switcher offers that window first and choosing it goes back to it.

## Not doing
- **WindowServer event stream** (`SLSRegisterConnectionNotifyProc`). The public Space-change notification plus the refresh at each summon covers it without another private symbol on a hot path. Revisit if windows on other Spaces prove stale in use.
- **Capturing windows on other Spaces.** A blank capture would replace a good picture. They keep their last one, or show the icon.

## Risks
- Private symbols disappear → `census()` returns nil and only the current Space is listed, as before.
- Trying element ids costs IPC → bounded by time and attempts; visiting the Space resolves the window anyway.
