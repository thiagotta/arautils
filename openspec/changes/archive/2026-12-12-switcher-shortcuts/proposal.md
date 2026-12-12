# More shortcuts, ⌘⇥ and exceptions

## Why
One shortcut for everything gets slow with many windows: going between two windows of one app means stepping over all others. Many people would rather keep their ⌘⇥ habit than learn ⌥⇥. And some apps, such as remote desktops, need the shortcut themselves.

## What changes
- Two more shortcuts, off until the user records them: windows of the active app, and windows on the screen in use.
- ⌘⇥ and ⌘` can be recorded. AraUtils then takes them from macOS while it runs, and gives them back however it ends.
- Exceptions per app: leave its windows out, or turn the shortcuts off while it is in front.

## Impact
- New capability `switcher-shortcuts`; `settings` changes.
- A helper, `arautils-guard`, runs only while a shortcut of macOS is taken over.
- Not included: any number of shortcuts with free filters. Three cover the known needs.
