# UX review: More shortcuts, ⌘⇥ and exceptions

## Plan review — 2026-12-12
| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | Major | An excluded app would give an empty panel for the active-app shortcut. | That shortcut ignores "leave out"; scenario added |
| 2 | Major | Shortcuts off in an app looks like a defect. | The menu bar menu says so |
| 3 | Major | Losing ⌘⇥ after a crash would be worse than not having the feature. | Guard process and mark in the preferences |
| 4 | Minor | With one screen the third row is useless. | Its text says it is for several screens; hiding it would make it vanish when undocking |
| 5 | Minor | The page grows past small displays. | It already scrolls |

## Screen review — 2026-12-12
Looked at: `settings-switcher*` in light and dark (defaults, changed, recording, refused, conflict, contested, small display).

| # | Severity | Finding | Resolution |
|---|---|---|---|
| 1 | — | Three rows read as one list; a refusal appears in the row it is about. | — |
| 2 | Minor | With ⌘⇥ the first row has four lines of text. | Each says something needed; the warning goes if ⌘⎋ and ⌘M prove to work live |
| 3 | Minor | Long app names are cut in the middle. | Intended: both ends stay readable |
| 4 | Minor | With switching off, the rows looked as if they worked. | A notice at the top gives the reason, seen in light and dark (`settings-switcher-off`) |

Not seen live: recording ⌘⇥, the app menu, the line in the menu bar menu, two displays.
