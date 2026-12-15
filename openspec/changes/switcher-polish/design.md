# Design

- **Apps as snapshots.** An app without windows is a `WindowSnapshot` with `isApp`, and an id made from its process id with the top bit set, which the WindowServer does not use. Selection, layout, search and sessions then need no second kind of item. Only the edges ask: focusing, tiles, pictures.
- **Without windows means answered.** The catalog offers an app only after a scan that was answered with no window and nothing undescribed. An app that did not answer is not offered.
- In an open session an app's tile stays as long as it runs, even if it opens a window meanwhile.
- **Choosing an app** is `NSWorkspace.openApplication`, the public equivalent of a click in the Dock.
- **Badges** come from the Dock's accessibility tree (`AXStatusLabel` of its app items, matched by `AXURL`). Read off the main thread when a session starts; no answer keeps the last ones.
- **Dragging.** The content view is a dragging destination for nearly everything, only to learn where the pointer is. Nothing inside it is one, or icons would cut holes into the panel. With ⌥ held, Escape is a hot key of the switcher, which the dragging app never sees; during a drag AraUtils sends that app an Escape of its own. Which app that is the modifier tap learns from the last click, at the annotated session tap, where a click already names its app. `FileOpening` finds out in the background which apps open the files, and `NSWorkspace` opens them.
- **Tabs of macOS.** Accessibility lists only the front tab, and the WindowServer does not count the others as visible, so one tile comes by itself. A live check showed the exception: while the window is minimised the app lists all its tabs. The WindowServer then has no entry for those behind, which tells them apart (`WindowReconciler.tabsBehind`).
