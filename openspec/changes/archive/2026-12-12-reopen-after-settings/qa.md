# QA: Reopen after System Settings quits the app

**Verdict:** Pass with gaps — everything around it works live; "Quit & Reopen" itself needs the user. Self-reviewed. 2026-12-12.

| What the user expects | Evidence | Result |
|---|---|---|
| Quit & Reopen brings AraUtils back | Read. The log of the user's attempt shows the quit request coming from SecurityPrivacyExtension, which the code recognises by path | not proven |
| The setup window shows that it worked | Live, started with the same option | works |
| An ordinary quit stays closed | Live: quit request from another program | works |

Cause of the original problem: System Settings sent the quit request, AraUtils quit within 15 ms, and the log shows no launch afterwards. Why macOS did not launch it is unknown. Being uninstalled is an unlikely cause: the app is registered with Launch Services at its build path.

## For the user to check
Next time a permission is changed in System Settings, choose Quit & Reopen → AraUtils comes back with the setup window.
