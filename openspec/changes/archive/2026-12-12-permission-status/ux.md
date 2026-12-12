# UX: A permission screen that tells the truth

## Job
Someone setting up AraUtils wants to switch on what it needs and see that it worked.

## Flow
| Screen Recording state | Row | Leaves by |
|---|---|---|
| Missing | Empty circle, "Allow…" | Allow in System Settings → Allowed after restart |
| Allowed after restart | Green check, "Restart" | Click → AraUtils quits and reopens → Allowed |
| Allowed | Green check, "Allowed" | |

Accessibility has two states, Missing and Allowed, and applies at once.

## Surface
Both buttons use the prominent style: blue means "still to do". A finished row has a check mark and no blue.

## Copy
| Where | Text |
|---|---|
| Accessibility | Lets AraUtils list your open windows and bring the one you choose to the front. |
| Screen Recording | Lets the switcher show a picture of each window. Without it, switching still works, with app icons instead. |
| Screen Recording, after allowing | Restart AraUtils to start showing window pictures. |
| Buttons | Allow… · Restart |

"Allow…" replaces "Open System Settings", because the first thing to appear is the system's own prompt.

## Alternatives considered
- **Keep "Optional" with a longer explanation** — the sentence says it better without the tag.
- **Restart by itself after allowing** — would close the window the user is looking at.
