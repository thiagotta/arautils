# Design

- **Live Screen Recording status.** `CGPreflightScreenCaptureAccess()` never changes inside a running process. While the setup window is open and the permission is missing, AraUtils starts itself every 1.5 s with `--screen-recording-status`, which exits at once with the answer. A child process counts as AraUtils, so the answer is AraUtils' own.
- **Stale entries.** A permission entry stores the signature it was granted to. When Accessibility is missing, any entry is either off or stale, so `tccutil reset <service> <own bundle id>` loses nothing. For Screen Recording the live status is checked first, so a fresh grant is never cleared. Only AraUtils' own entry is touched, and only when the user clicks.
- **Restart.** A small shell waits for the process to exit, then opens the bundle, so the single-instance check does not see the old copy.
