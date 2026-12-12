# Design

- `OnboardingWindowController.show()` activates the app and also calls `orderFrontRegardless()`. Since macOS 14 activation is a request the system may decline, and then an ordinary window would open behind the frontmost app. `.moveToActiveSpace` brings it to the Space in use.
- `applicationShouldHandleReopen` shows the setup window. Launch Services sends it when a running app is opened again, from Finder, Spotlight, `open`, or AraUtils relaunching itself.
- `MenuBarIcon` maps on/off to symbol and description. It is separate from the status item so the snapshot gallery can draw it. `AppDelegate` already reports switcher state on every permission change.
