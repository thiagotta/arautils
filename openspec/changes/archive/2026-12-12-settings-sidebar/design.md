# Design

- `SettingsWindowController` holds an `NSSplitViewController`: a SwiftUI sidebar list and one SwiftUI page view, both reading a `SettingsNavigation` object.
- `AppWindows` (AraUtils) knows the open windows of AraUtils, in order of use. From that follow the activation policy (`.regular` while there are any, `.accessory` otherwise) and what the catalog is told.
- Own windows enter the catalog as ordinary facts from AppKit, not through Accessibility: asking oneself from a background thread would run AppKit there. `AXWindowSource.setOwnWindows` takes them; `WindowFocuser` and `WindowOperator` act on them through AppKit.
- The switcher panel has `canHide = false`, because AraUtils can now be hidden (⌘H, "Hide Others") and the switcher must still appear.
- `ReturnTrip` polls once a second while the user is in System Settings on our behalf, and brings the window forward when the condition holds. It ends with the window, or after ten minutes.
