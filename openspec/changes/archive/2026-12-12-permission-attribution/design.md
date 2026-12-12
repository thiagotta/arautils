# Design

`LaunchIdentity.isOwn` compares `getpid()` with `responsibility_get_pid_responsible_for_pid`, resolved with `dlsym` like every private symbol; if it is missing, the app starts normally. `relaunch()` runs `/usr/bin/open` on the bundle with a `--relaunched` flag. That flag skips the check, so the app can relaunch at most once.

*Alternative:* spawning with `responsibility_spawnattrs_setdisclaim`. Rejected: a second private symbol, and the process would still be a child of the shell.
