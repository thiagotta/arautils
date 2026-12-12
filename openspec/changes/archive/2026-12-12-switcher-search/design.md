# Design

**1. Search is a mode of the session, not a second feature.** `SwitcherMachine` gets `beginSearch`, `resultsChanged` and `confirm`; while searching, `holdReleased` does nothing. Indices then count results: matching windows, then tabs. `SwitcherCoordinator` keeps the session's windows and maps indices through `SearchResults`.

**2. Matching is pure.** `WindowSearch` in `SwitcherCore`: words are ANDed; each scores by place (whole text, start, start of a word, initials, inside) and by field (title, app or host, rest of the address). No loose letter-by-letter matching: it finds nearly everything and ranks badly.

**3. The panel becomes key without activating AraUtils.** A non-activating panel can have the keyboard while the app in front stays active, as Spotlight does. A real `NSTextField` then gives input methods, accents, paste and VoiceOver for free. Before that moment nothing changes: the panel still cannot become key during ordinary switching. Global hot keys for every letter would lose input methods and block the keys of other apps.
- A local event monitor sees key events first. Until the modifier is let go it removes it from them, and it drops repeats of the S that started the search.
- ⌘A, C, V, X and Z edit. Other ⌘ combinations do nothing, because AraUtils' own menu would quit the app with ⌘Q.
- On Return the panel goes first and the window is focused afterwards, so that giving up the keyboard cannot take it from the new window.

**4. Tabs through Apple events.** Accessibility shows tab titles in some browsers but addresses in none. Safari and Chromium browsers have scripting dictionaries with title, address and "select this tab". `BrowserScripting` builds the events itself: AppleScript's own component belongs on the main thread, and events can be sent from any. Per window: titles, addresses, identities, active tab. One queue per browser, one second of patience.
- Supported: Safari, Safari Technology Preview; Chrome, Brave, Edge, Vivaldi, Opera, Chromium and their preview versions, which share one dictionary. Tested here: those installed.

**5. Which window is it?** Safari's window id is the WindowServer's. Chromium's is its own, so windows are paired by position and size, then by title where several share a frame. A window that cannot be paired still offers its tabs; choosing one asks the browser to raise it.

**6. Permission.** `AEDeterminePermissionToAutomateTarget` tells the state without asking, and asks only when told to. Both block, so they run in the background. It needs the browser to run.

**7. Privacy.** Tabs live in the coordinator's search state and go with it. Logs have counts and durations only. Private windows are treated like others, since their windows are listed too and Safari does not tell them apart.

## Risks
- Another app could not get its keyboard back after a search: covered by letting macOS do it (the panel is only ordered out), to be seen live.
- A Chromium browser may change its dictionary: its tabs are then missing, nothing else.
