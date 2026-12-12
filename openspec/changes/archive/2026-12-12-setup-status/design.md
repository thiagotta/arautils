# Design
`SetupStatus` (observable) holds whether the switcher runs and which other switcher is running; the setup window renders it together with `Permissions`. Other switchers are recognised by bundle id. Only AltTab is listed, because its default shortcut is known to be ⌥⇥. Quitting uses `NSRunningApplication.terminate()`, the same as choosing Quit, and only on a click.
