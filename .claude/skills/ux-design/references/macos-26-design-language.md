# macOS 26 design language for utility apps

Guidance for arautils surfaces. Where this file names an API, confirm it in the installed SDK headers before relying on it (for example `grep -r NSGlassEffectView "$(xcrun --show-sdk-path)/System/Library/Frameworks/AppKit.framework/Headers"`). The names here are pointers, not guarantees.

## Contents

1. Materials and Liquid Glass
2. Shape and corner radii
3. Typography
4. Spacing and density
5. Colour
6. Iconography
7. Motion
8. Accessibility
9. Patterns: HUD panel, menu bar item, settings window, permission prompt, shortcut recorder

## 1. Materials and Liquid Glass

- macOS 26 introduces Liquid Glass: a translucent, refractive material for the layer that floats above content (toolbars, sidebars, floating panels, controls). Content itself is not glass.
- Use glass for the **container of a floating utility surface** (the switcher panel) and for floating controls. Do not put glass on glass; nested elements inside a glass container use plain fills, vibrancy or a subtle tint.
- AppKit: `NSGlassEffectView` (set its `contentView`; has `cornerRadius` and `tintColor`) and `NSGlassEffectContainerView` for grouping several glass shapes. SwiftUI: `.glassEffect(_:in:)` and `GlassEffectContainer`.
- Fallback material when glass is unavailable or Reduce Transparency is on: an opaque or near-opaque system background (`NSColor.windowBackgroundColor`) with a hairline separator-colour border. `NSVisualEffectView` with `.hudWindow` or `.popover` material is the pre-26 equivalent and still valid inside ordinary windows.
- Text and icons on glass must use vibrant label colours (`labelColor`, `secondaryLabelColor`) so they adapt to whatever is behind. Avoid fixed greys.
- Glass adapts to the content beneath it, so always check a surface over a bright wallpaper, a dark wallpaper and a busy window.

## 2. Shape and corner radii

- Corners are **concentric**: an inner shape's radius equals the outer radius minus the padding between them. A 24 pt panel with 12 pt padding holds 12 pt tiles. Mismatched radii are the most common tell of a non-native surface.
- Use continuous (squircle) corners: `cornerCurve = .continuous` on layers, `RoundedRectangle(cornerRadius:style: .continuous)` in SwiftUI.
- Typical radii on macOS 26: windows about 26 pt, floating panels 20–28 pt, cards and tiles 10–16 pt, thumbnails and small wells 6–8 pt, capsule for pill controls.
- Hairlines are 1 physical pixel (`1 / backingScaleFactor`), not 1 pt.

## 3. Typography

- System font only (SF Pro via `NSFont.systemFont` / `.preferredFont(forTextStyle:)`). No custom fonts in working surfaces.
- macOS text styles (default sizes): largeTitle 26, title1 22, title2 17, title3 15, headline 13 semibold, body 13, callout 12, subheadline 11, footnote 10, caption 10.
- A HUD viewed at a glance from a distance can go larger than body for the primary label: 13–15 pt medium for item titles, 11–12 pt for secondary. Keep to two sizes and two weights per surface.
- Truncate window titles in the middle or at the tail with an ellipsis, never wrap to unpredictable heights on the hot path. App names do not truncate if avoidable.
- Use monospaced digits (`monospacedDigitSystemFont`) for counters and shortcuts so they do not jitter.
- Sentence case everywhere. No full stops in labels; full sentences in explanations.

## 4. Spacing and density

- 4 pt base grid. Preferred steps: 4, 8, 12, 16, 20, 24, 32.
- Padding inside a floating panel: 12–16 pt. Gap between tiles: 8–12 pt. Gap between an icon and its label: 6–8 pt.
- Minimum pointer target 24×24 pt; comfortable 28–32 pt. Close and action buttons that appear on hover still need this size.
- Utilities should be dense enough to scan in one fixation but never cramped: when in doubt, shrink content before shrinking gaps.

## 5. Colour

- Semantic system colours only: `labelColor`, `secondaryLabelColor`, `tertiaryLabelColor`, `separatorColor`, `controlAccentColor`, `selectedContentBackgroundColor`. They track appearance, accent and contrast settings for free.
- Selection uses the user's accent colour (`controlAccentColor`), as a fill at reduced opacity plus a full-strength border or ring, so it stays visible on any backdrop. Selection must be identifiable without relying on colour alone (ring thickness, scale or elevation).
- Status colours (red for destructive, orange for warnings) only where meaning requires them.
- Minimum contrast 4.5:1 for text, 3:1 for essential non-text indicators, measured against the worst-case backdrop.

## 6. Iconography

- SF Symbols for all glyphs, matching the weight and scale of adjacent text (`NSImage(systemSymbolName:)` with `SymbolConfiguration`).
- App icons come from `NSRunningApplication.icon` / `NSWorkspace.icon(forFile:)`; draw them at integral sizes (16, 32, 64, 128) to stay crisp. Do not mask, tint or round them further.
- State badges (minimised, hidden, full screen, Space number) are small symbols in a consistent corner, with a tooltip or accessibility label.
- The app icon itself is a layered icon made with Icon Composer on macOS 26; a flat placeholder is acceptable until then.

## 7. Motion

- The hot path does not animate. Summon and dismiss are immediate (or a fade of 80 ms or less that never delays input). Selection moves instantly.
- Where motion aids understanding (a panel resizing, a settings pane change), use 150–250 ms with the system's default spring or ease-out. Never block input during an animation.
- Respect `NSWorkspace.shared.accessibilityDisplayShouldReduceMotion`: replace movement with a cross-fade or nothing.
- Nothing loops or pulses to attract attention.

## 8. Accessibility

Check each of these; they are system settings users really enable.

- **Reduce Transparency** (`accessibilityDisplayShouldReduceTransparency`): swap glass for the opaque fallback.
- **Increase Contrast** (`accessibilityDisplayShouldIncreaseContrast`): stronger borders, no low-opacity text.
- **Reduce Motion**: see Motion.
- **Text size**: prefer text styles over fixed sizes in settings windows so they scale.
- **VoiceOver**: every interactive element has a role and label; a HUD list exposes items as a list with the selected item announced ("Safari, Inbox, window 2 of 7"). Custom-drawn views implement `NSAccessibility` protocols.
- **Keyboard**: full operation without a pointer; visible focus or selection at all times.
- **Colour independence**: no state conveyed by hue alone.

## 9. Patterns

### HUD panel (switcher, pickers)

- Borderless non-activating `NSPanel`, floating above everything including full-screen apps, centred on the screen the user is working on. It must not activate the app or change the frontmost app until the user commits.
- Glass container, 20–28 pt radius, 12–16 pt padding, soft system shadow. No title bar, no close button; Escape and click-outside dismiss.
- Content is a grid or row of tiles. The panel sizes to content up to a maximum share of the screen (about 80–90% width, 70–80% height), then scrolls. The selected item is always fully visible.
- Selection: accent ring plus subtle fill. Hover: lighter fill only, and it never steals selection from the keyboard unless the pointer actually moves.
- Empty state: one short centred line ("No windows open"), never an empty box.
- First paint must not wait for images. Show icons and titles at once; thumbnails fade or pop in as they arrive, in fixed-size slots so nothing reflows.

### Menu bar item

- Template (monochrome) symbol image, 16–18 pt, so it adapts to the menu bar appearance. Standard `NSMenu`, not a custom popover, unless real controls are needed.
- Menu order: status or primary actions, Settings… (Cmd-,), About, Quit (Cmd-Q). Offer a way to hide the icon only if the app is still reachable another way.

### Settings window

- SwiftUI `Settings` scene with standard `Form` in `.grouped` style; tabs along the toolbar for up to about six sections, sidebar beyond that. One window, not resizable unless content needs it.
- Labels on the left in sentence case, controls on the right, explanatory footnote text beneath in secondary colour. Changes apply immediately; no Save button.
- Group by what the user is trying to do ("Shortcuts", "Appearance", "Windows shown"), not by implementation.

### Permission prompt

- Explain before the system dialog appears: what the permission is, the concrete benefit ("Accessibility lets arautils see and focus your windows"), and what works without it.
- One primary button that opens the exact System Settings pane; the window updates itself the moment permission is granted, with no restart where avoidable.
- Never loop the prompt. If the user declines, degrade gracefully and leave a quiet way back in the menu.

### Shortcut recorder

- A field that shows the current shortcut with key symbols (⌥⇥), enters a clear recording state on click, accepts Escape to cancel and Delete to clear, and warns about conflicts with system shortcuts in plain words.
