# Screen capture on macOS

Research for the screenshot tools: what Shottr does, what macOS 26 offers to build it with, and where the difficulties are. The plan that follows from it is in [screen-capture-roadmap.md](../screen-capture-roadmap.md).

Researched on 2026-12-14. Each claim is one of these:

- **SDK**: read in the headers or Swift interfaces of the macOS 26 SDK on this Mac.
- **Vendor**: stated by the maker on its own site, not measured by us.
- **Reported**: from the press, a forum or a search summary.
- **Open**: not known yet; has to be tried in the running app.

Nothing here comes from the source code of another app. Several open-source screenshot apps are GPL (macshot) or Business Source (Capso); their code must not be ported.

## 1. What Shottr does

Version 1.10 of 9 November 2026. Vendor claims 17 ms to take a screenshot and about 165 ms to show it, in a 2.5 MB download ([shottr.cc](https://shottr.cc/)).

| Area | Features |
|---|---|
| Capture | Area, full screen, active window, any window, scrolling (both directions), repeat the last area, after 3 s |
| Precise selection | Frozen screen, magnifier, 10× zoom, slower cursor, nudging by keys, square |
| After capture | Editor or a floating thumbnail, chosen by the user: copy, save, read text, pin, drag out as a file |
| Annotate | Crop, text, arrows, rectangles, ovals, freehand, highlighter, spotlight, step counter, magnifier callout, hand-drawn style |
| Hide things | Blur, pixelate, erase; a mode for text only |
| Measure and colour | Ruler, guides, colour under the pointer, average colour, contrast (WCAG and APCA) |
| Read | Text recognition and QR codes, straight to the clipboard |
| Pin | Borderless always-on-top picture, resized by scrolling |
| Combine | Several captures on one canvas, overlay and before/after, backdrops |
| Share and automate | Upload to its own cloud or S3, `shottr://` addresses |

Sources: [features and tips](https://shottr.cc/), [release notes](https://shottr.cc/newversion.html), [URL schemes](https://shottr.cc/kb/urlschemes), [uploads](https://shottr.cc/kb/upload/).

### What to learn from it

- **Precision came from freezing.** Its guides long recommended capturing the full screen and cropping in the editor, calling direct area capture less convenient in the long run ([start guide](https://shottr.cc/kb/startguide), [precision](https://shottr.cc/kb/precision)). Newer versions freeze the screen and add the magnifier during the selection itself. The vendor's pages disagree on whether that arrived in 1.9 or 1.10. We should freeze from the start, because the magnifier, nudging, colours and measuring all need the pixels to stand still.
- **What happens afterwards differs between people.** Shottr asks at the first capture whether to show the editor or a thumbnail. Reviews single out the overlay of CleanShot X with its direct actions as that app's main advantage ([Setapp](https://setapp.com/app-reviews/cleanshot-x-vs-shottr), which sells CleanShot X).
- **Its release notes show the hard parts**: scrolling capture that fails on some Macs and is choppy in Terminal, VS Code and Finder columns ([FAQ](https://shottr.cc/kb/faq)); macOS refusing to activate the app from a shortcut; delays when copying on a busy Mac; undo that loses the style of shapes.
- **Shottr also runs into ⌘⇧3 and ⌘⇧4**: macOS owns them, and its guide has the user switch them off in System Settings.

### What not to copy

| Feature | Why not |
|---|---|
| Upload | Needs a service, accounts and moderation; AraUtils sends nothing anywhere |
| Hand-drawn style, backdrops, before/after GIF | Decoration; far from "small and fast" |
| Video | A different product; Shottr leaves it out, too |

## 2. Taking the picture

ScreenCaptureKit is the only supported way. `CGWindowListCreateImage` is marked obsolete from macOS 15 (SDK).

| Call (SDK) | Since | Use for us |
|---|---|---|
| `SCScreenshotManager.captureScreenshot(rect:configuration:)` | 26.0 | A display. Takes a rectangle in points, independent of displays, and needs no list of windows first |
| `SCScreenshotManager.captureScreenshot(contentFilter:configuration:)` | 26.0 | One window, without what covers it |
| `SCScreenshotManager.captureImage(contentFilter:configuration:)` | 14.0 | Already used for the switcher's pictures |
| `SCStream` | 12.3 | Many frames: scrolling capture |

`SCScreenshotConfiguration` (SDK) has what we need: `showsCursor` (**on** unless switched off), `ignoreShadows`, `includeChildWindows`, `dynamicRange` (SDR, HDR or both) and `displayIntent`. The SDR picture has the colour space of the display. It can also write HEIC, JPEG or PNG to a file by itself, but a file made that way cannot be cropped first.

Open, to be tried first in `capture-area`:

- How long capturing one display takes, and whether several run side by side.
- Whether the default size is in physical pixels when only a rectangle is given. The header says "the width of the content being captured".
- Whether an open menu survives our shortcut and is in the picture.
- How the result looks on an HDR display. We take SDR: it can be pasted anywhere.

Reported: on some macOS 26 versions, capturing the window of the pointer fails when the pointer is enlarged ([Apple forums](https://developer.apple.com/forums/thread/819931), no answer from Apple). We leave the pointer out.

## 3. Choosing an area

Two ways to do it:

| | Live screen under a clear overlay | Frozen picture in the overlay |
|---|---|---|
| First frame | At once | Crosshair at once, the still picture after the capture |
| What you get | The screen when the button is released | Exactly what you saw |
| Tooltips, menus, video | May change or close meanwhile | Kept |
| Magnifier, colours, measuring | Need a stream of their own | Read from the picture |
| Our overlay in the picture | Has to be kept out | Still clear when the picture is taken |

Frozen it is. The price is that the selection waits for the capture, so that time is the number to watch.

`/usr/sbin/screencapture -i` would give a selection for free, but the look and keys would be Apple's, and none of the later steps could build on it.

The overlay is a borderless non-activating panel per display, above the menu bar. Our search field already shows that such a panel can take the keyboard while the app in front stays active.

**Coordinates.** AppKit measures from the bottom left of the first display, ScreenCaptureKit and the window list from its top left, and pictures count pixels. The conversion belongs in one pure, tested place. Edges have to land on whole pixels, or the borders of a capture turn blurred.

**Windows.** `CGWindowListCopyWindowInfo` gives the frames from front to back and is not deprecated (SDK). Read when the screen is frozen, it fits the picture. A window is then captured by itself, so nothing covering it is in the result.

## 4. Permission

Everything needs Screen Recording, which AraUtils already explains and requests. It does not need Accessibility, until scrolling capture, which has to send scroll events.

Since macOS 15, macOS asks again from time to time whether an app may go on recording the screen; about monthly, and less often for apps in regular use from 15.1 ([MacRumors](https://www.macrumors.com/2024/08/15/macos-sequoia-screen-recording-app-permissions/), [15.1](https://macrumors.com/2024/10/07/apple-screen-recording-popup-update)). Reported for apps using ScreenCaptureKit as well. Open: how macOS 26 does it, and what a capture returns while the question is showing.

Windows whose app forbids capturing, and protected video, are missing or black. That is macOS' decision, and not an error we can detect reliably.

## 5. Clipboard and files

- A picture from a Retina display needs its resolution (144 dpi) in the PNG, or it is pasted at twice its size.
- Encoding a full screen as PNG takes noticeable time and must not happen on the main thread. "Copied" may only be shown once it is true.
- Desktop, Documents and Downloads are protected by macOS: the first file written there makes it ask. `~/Pictures/Screenshots` as the default should avoid that question. Open: that a folder the user picks in the open panel counts as permission.

## 6. Shortcuts

macOS uses ⌘⇧3, ⌘⇧4 and ⌘⇧5, and the first two with ⌃ for the clipboard. Like the app switcher's, they can be switched off only for the whole system, and stay off if the app that did it dies. `ShortcutTakeover` and `arautils-guard` solve exactly this for ⌘⇥, but know only ⌘⇥ and "move focus to next window", each as a pair with its ⇧ variant. Extending them is a change of its own.

Until then: defaults that macOS leaves free, ⌘⇧2 for an area (one that Shottr's release notes also mention) and ⌘⇧1 for the full screen. Anyone who switches off Apple's in System Settings can record ⌘⇧4.

The rules of the switcher's recorder do not fit: it refuses ⇧, because ⇧ steps back there.

## 7. Building blocks for later

| Feature | Building block | Difficulty |
|---|---|---|
| Text recognition | Vision `RecognizeTextRequest` (accurate or fast) (SDK); runs on the Mac | Low |
| Tables, paragraphs | Vision `RecognizeDocumentsRequest` (SDK) | Low |
| QR and bar codes | Vision `DetectBarcodesRequest` (SDK) | Low |
| Colour anywhere | `NSColorSampler` (SDK) with Apple's own magnifier; or our frozen picture | Low |
| Pin | A floating panel | Low |
| Annotations | Our own canvas: shapes as values, undo, drawing into the export | High; most of the work in an editor |
| Measuring | Looking for edges from the pointer outwards in the frozen picture | Medium |
| Scrolling | `SCStream` plus scroll events plus finding the overlap of two frames | High, and never perfect |

**Hiding text.** Blurred and pixelated text can be reconstructed: [Depix](https://github.com/beurtschipper/depix) does it for pixelated screenshots, and a [2016 study](https://petsymposium.org/popets/2016/popets-2016-0047.php) found neither method suitable for redaction. Our tool for hiding things should therefore fill with a solid colour first, and offer pixelation as a matter of looks. Either way the original pixels must be gone from the exported file.

**Scrolling.** Let the user scroll at first, and put the frames together; sending scroll events comes second. Headers that stay in place, pages that load while scrolling, and repeating content are the known troubles.

## 8. Not checked

- Shottr and CleanShot X were not run for this; their behaviour is taken from their pages and from reviews, some of which are written by competitors or resellers.
- Apple's web documentation for Vision and `NSColorSampler` could not be read automatically; the facts above come from the SDK.
- No capture was timed. The first task of `capture-area` does that.
