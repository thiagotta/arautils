# Ways to break it

**Is it all there?**
- Does the feature have a way in, a way out, feedback, and a way to recover? Can the user find it without reading the README?
- Does every state the app shows match reality *right now*, and update when reality changes?
- Is every name, label and colour consistent? The product is AraUtils.

**Permissions and identity**
- Never granted, granted, revoked while running, granted to an older build, granted but waiting for a restart.
- Does every system prompt name AraUtils? Is any prompt hidden behind another window?

**The user's real Mac**
- Other utilities on the same shortcut (other switchers, Raycast, window managers): who wins, and does the user find out?
- An older copy of AraUtils still running; the app moved or rebuilt while running.
- One display and several, a display unplugged while the switcher is open, the notch, Stage Manager.

**Amounts**
- No windows, one, forty. Very long titles, no title, emoji, right-to-left text.

**Timing**
- Faster than the app expects: a quick tap, a double press, releasing keys in the other order, switching again before the last switch finished.
- Slower: a hung app, a long Space animation, the first summon after wake.

**Interference**
- Sleep, lock, fast user switching, Mission Control, another full-screen app, a menu or dialog already open.
- Secure input (a password field has focus): does the shortcut still work, and can the user get out?

**Cost**
- Idle CPU close to 0%, memory steady after fifty summons, no recording indicator while the switcher is closed.
- The latency budgets in `ux.md`, measured from the app's log.

**Nothing else broke**
- Run `scripts/test.sh`, then the journeys next to the change.
