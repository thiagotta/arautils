# Design

**1. The machine knows whether release switches.** `SwitcherMachine` gains `isArmed`. An action disarms; moving or selecting another tile, or a failed action, arms again. Release commits only when armed. It returns effects for the ring, so view and behaviour cannot disagree.

**2. Actions are requests.** `WindowActing.perform` reports whether the app accepted; the catalog reports what really happened. Tiles and badges change only through the catalog. `SwitcherCoordinator` copies minimised, hidden and full-screen state into the open session; order, titles and desktop labels stay fixed.

**3. Surviving a close.** The coordinator re-arms one second after a close, three after a quit, if the window is still listed and still selected.

**4. `WindowOperator`.** Off the main thread and apart from the focus queue, so a hung app delays nothing. Close presses the window's close button; minimise and full screen set attributes after checking they can be set; hide and quit use `NSRunningApplication`. A timeout counts as accepted, since the app may still act. The app is re-scanned 0.15 s and 0.6 s later, because not every app sends notifications.

**5. Letters by layout.** `KeyboardLayout` finds the key that types a letter in the current ASCII-capable layout, cached until the input source changes, with US positions as fallback.

**6. Reflow under the pointer.** When a tile goes, others slide under the pointer. The dead zone starts again from the pointer's position, the controls go, and clicks are ignored for a double click. When the panel shrinks, a clear window of the old size stays below it for as long, so the second click does not land in the app behind. Action keys pause for 0.3 s for the same reason.

**7. Requests are numbered.** A window can have several requests under way. Only the latest may turn the ring back to the accent colour. Departures are tracked per window for close and per app for quit.

Actions and keys are the conventional ones, which AltTab also uses (from its public documentation); no code is taken from it.

## Risks
- Q is next to ⇥. The panel must be visible, there is no repeat, and quitting is the polite kind, so apps with unsaved work ask.
- ⌥ with other letters still reaches the app in front, as before. `switcher-search` will capture them.
