# Design

## Facts (macOS 26.6, read-only probes)
- macOS numbers its shortcuts: ⌘⇥ is 1, ⇧⌘⇥ is 2, "move focus to next window" is 27 and its ⇧ variant 220. The keys behind 27 follow the keyboard and the user's choice, so they are read, not assumed.
- `CGSGetSymbolicHotKeyValue`, `CGSIsSymbolicHotKeyEnabled` and `CGSSetSymbolicHotKeyEnabled` exist, and a plain helper process may call them. Switching one off is documented by others to outlive the process that did it.
- Bounds of 40 windows take about 0.5 ms from the WindowServer, which unlike an app does not hang.

## Decisions

**1. Scopes, not filters.** `SwitcherScope` is `allWindows`, `activeApp` or `screen`. The scope of a session decides its keys to hold. Alternative: any number of shortcuts, each with its own filters. Rejected: a settings page of its own for needs nobody has named.

**2. Taking over.** `ShortcutTakeover` switches the numbers off and on and remembers which it took. Order: write the mark to the preferences, tell the guard, then switch off. Giving back is the reverse.

**3. The guard.** A signal handler cannot run on SIGKILL, so another process has to give the shortcuts back. `arautils-guard` reads the taken numbers from a pipe; when the pipe closes, for whatever reason, it switches them on and ends. It accepts only the four known numbers. It starts with the first takeover and stays, so a late guard can never undo a newer takeover. If it dies, AraUtils starts it again, once; failing that, it gives the shortcuts back. Alternative: an event tap that swallows ⌘⇥, which vanishes with its process. Rejected: it wakes AraUtils for every key typed anywhere, and delays it.

**4. Screen.** Positions are asked for when the shortcut is pressed and only with several screens. This is the one query on the summon path: to the WindowServer, 0.5 ms, with "no answer" meaning all windows. Alternative: observing every window move. Rejected: constant work for a rare question.

**5. Reasons to let go.** Recording and an excepted app in front both suspend the shortcuts. They are kept as a set, so the end of one does not undo the other.

**6. Exceptions by bundle identifier.** The name is stored only to show an app that is no longer installed.

**7. Who decides.** `ShortcutControl` holds the shortcuts, the reasons to let go and what macOS refused, behind closures, so that rollback and suspension are unit-tested. What was refused is given back to macOS.

**8. Checking again.** Another switcher or System Settings can switch ⌘⇥ on again. When an app comes to the front, after waking and when settings open, taken shortcuts are switched off again if needed. A shortcut that only became one of macOS' own since, for example with another keyboard layout, is taken then as well.

## Risks
- If AraUtils hangs instead of ending, ⌘⇥ does nothing until it is force quit. A heartbeat would cover this at the price of waking two processes all day.
- With ⌘ held, macOS lists ⌘Esc and ⌘M as its own. The settings window says they may not work in the switcher. To be seen live.
- If AraUtils and the guard are both killed at once, ⌘⇥ stays off until AraUtils starts again or the user logs out.
