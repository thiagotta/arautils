# UX: more marks in the editor

**Job:** point out, number, dim around, or blur parts of a capture as quickly as circling them with the pen.

**Moments:** finding the tool (it is where its sibling is, or a key away); one drag or click places the mark; the result looks like what the editor showed.

## Tools
Five tools join the six. Three are variants of tools that exist and share their button; two are new buttons.

| Button | Tools in it (key) | What one does |
|---|---|---|
| Pen ▾ | Pen (P), Highlighter (H) | Highlighter: a wide translucent stroke, multiplied into the picture so that text under it stays readable. Width 12, 20 or 32 points for Thin, Medium, Thick; 45 % opacity. Shift: straight. |
| Shape ▾ | Box (R), Oval (O) | Oval: the ellipse inside the dragged rectangle; Shift: circle. |
| Step | Step (N) | A click puts a numbered disc, 1 then 2 then 3: one more than the highest step on the capture. Diameter 22, 30 or 42 points; its number white, or black on yellow and white. Dragging before letting go places it where let go. |
| Spotlight | Spotlight (S) | A dragged rectangle stays bright; everything else on the capture is dimmed by 50 % black. Several spotlights dim once, around all of them. Marks are not dimmed. |
| Hide ▾ | Cover (B), Pixelate (X) | Pixelate: the area turned into blocks of 12 points of their average colour. Its help says text may still be guessed, and Cover hides it fully. |

A button with ▾ shows the tool last chosen in it. Click chooses that tool; holding the button, or clicking its small triangle, opens a menu of both with their keys. The keys choose either tool directly.

Colour and size apply to Highlighter, Oval and Step as to the others; Spotlight and Pixelate have neither, so choosing them leaves the colour and size controls as they were (not disabled: they apply to the next mark of another kind, and to a selected mark).

## Flow
| State | What the user sees | Next |
|---|---|---|
| Tool chosen | the button pressed, crosshair | drag or click |
| Drawing | the mark grows under the pointer; spotlight: the dimming follows | let go → added and selected |
| Step held | the disc with its number under the pointer | let go → placed |
| Selected | dashed outline, as for every mark | move, restyle, delete |

Unhappy paths:
- Spotlight and Pixelate stay on the capture, as Cover does: they do not grow the frame, and parts past the edge are cut.
- Deleting step 2 of 3 leaves 1 and 3; the next is 4. Numbers are not changed behind the user's back; Undo exists.
- A click under 4 points of drag with Highlighter adds nothing, as with the pen. A Step needs no drag.
- Selecting: a click inside a spotlight or pixelated area picks a mark drawn on top of it first.

## Surface
Toolbar: tools as one segmented control of nine 32-point segments (Select, Crop, Pen ▾, Arrow, Shape ▾, Text, Step, Spotlight, Hide ▾); the window's minimum width grows from 820 to 900 so that the toolbar never overflows. Symbols: `highlighter`, `oval`, `1.circle`, `flashlight.on.fill`, `checkerboard.rectangle`.

Drawing order on the picture: the capture, then covers and pixelated areas, then the spotlight's dimming, then all other marks in the order they were added. So marks are never dimmed and hidden content is dimmed like the rest.

## Input
| Key | Tool |
|---|---|
| H | Highlighter |
| O | Oval |
| N | Step |
| S | Spotlight |
| X | Pixelate |
Existing keys unchanged. Shift as for their siblings.

## Motion
None.

## Copy
Tool names and help: "Highlighter (H)", "Oval (O)", "Step (N)", "Spotlight (S)", "Pixelate (X) — text may still be guessed; Cover hides it". Button names for VoiceOver: "Pen and highlighter", "Box and oval", "Cover and pixelate". A shared button's help names the other tool too: "Box (R) — hold for Oval (O)".

## Budgets
Each drag step draws within one frame (median under 8 ms on a full-screen capture), pixelate included: the live check measures it.

## Alternatives considered
- **All eleven tools as buttons** — 352 points of segments and a 990-point minimum window, for tools that are mostly variants.
- **Renumbering steps after a deletion** — changes marks the user did not touch.
- **Spotlight as a mark like the others, dimming marks drawn before it** — the order of drawing would decide whether an arrow is dimmed, which nobody can predict.
- **Blur instead of blocks** — looks softer but hides less, and gaussian blur is easier to undo than blocks.
