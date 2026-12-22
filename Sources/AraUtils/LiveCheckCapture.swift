import AppKit
import CaptureCore
import CapturePlatform
import CaptureUI
import AraDesign
import AraCore
import AraPlatform
@preconcurrency import ScreenCaptureKit

/// Takes real pictures of the screen. They are looked at in memory and saved nowhere.
extension LiveCheck {
    static func checkCapture() async {
        guard CGPreflightScreenCaptureAccess() else { return report(false, "Screen Recording is allowed for AraUtils") }
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        guard session?["CGSSessionScreenIsLocked"] as? Bool != true else { return report(false, "The screen is unlocked") }
        NSApp.setActivationPolicy(.accessory)
        if CommandLine.arguments.contains("session") { return await checkSession() }
        if CommandLine.arguments.contains("precision") { return await checkPrecision() }
        if CommandLine.arguments.contains("thumbnail") { return await checkThumbnail() }
        if CommandLine.arguments.contains("text") { return await checkText() }
        if CommandLine.arguments.contains("pin") { return await checkPin() }
        if CommandLine.arguments.contains("editor") { return await checkEditor() }
        // First: later checks leave AraUtils the active app, and a pin's keys are checked as in use,
        // with another app in front.
        await checkPin()
        await checkFreezing()
        await checkClearOverlay()
        await checkOpenMenu()
        await checkSession()
        await checkPrecision()
        await checkThumbnail()
        await checkText()
        await checkEditor()
        await checkCoveredWindow()
    }

    private static func pause(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }

    private static func checkFreezing() async {
        let displays = ScreenFreezer.displays()
        let freezer = ScreenFreezer()
        var times: [Double] = []
        for run in 1...10 {
            let start = ProcessInfo.processInfo.systemUptime
            do {
                let frozen = try await freezer.freeze(displays)
                times.append((ProcessInfo.processInfo.systemUptime - start) * 1000)
                if run == 1 {
                    for item in frozen {
                        let size = "\(item.image.width) × \(item.image.height) pixels for \(Int(item.display.frame.width)) × \(Int(item.display.frame.height)) points at \(item.display.scale)×"
                        report(
                            item.image.width == Int(item.display.frame.width * item.display.scale)
                                && item.image.height == Int(item.display.frame.height * item.display.scale),
                            "Display \(item.display.id) is captured in its own pixels: \(size)"
                        )
                        print("  – colour space: \(item.image.colorSpace?.name as String? ?? "the display's own"), \(item.image.bitsPerComponent) bits")
                    }
                }
            } catch {
                return report(false, "Freezes the screen: \(error)")
            }
            await pause(0.2)
        }
        print("  – all displays, ten runs: \(times.map { String(Int($0)) }.joined(separator: ", ")) ms")
        let median = times.sorted()[times.count / 2]
        report(median <= 150, "Freezes \(displays.count) display(s) in at most 150 ms (median)", median / 1000)
    }

    /// A window of our own with a pattern, so that nothing else on the screen can change the result.
    private static func checkClearOverlay() async {
        guard let display = ScreenFreezer.displays().first, let screen = NSScreen.screens.first else { return }
        let window = NSPanel(contentRect: NSRect(x: screen.frame.midX - 150, y: screen.frame.midY - 100, width: 300, height: 200),
                             styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.level = .popUpMenu
        window.contentView = PatternView(frame: NSRect(x: 0, y: 0, width: 300, height: 200))
        window.isReleasedWhenClosed = false
        window.orderFrontRegardless()
        defer { window.orderOut(nil) }
        await pause(0.3)
        let area = CGRect(x: window.frame.minX, y: screen.frame.maxY - window.frame.maxY, width: 300, height: 200)
        func bytes() async -> Data? {
            guard let frozen = try? await ScreenFreezer().freeze([display]).first,
                  let cut = frozen.image.cropping(to: SelectionGeometry.pixels(of: area, on: display)) else { return nil }
            return pixels(of: cut)
        }
        let without = await bytes()
        let overlay = CaptureOverlayController()
        let start = ProcessInfo.processInfo.systemUptime
        overlay.cover(ScreenFreezer.displays())
        let shown = ProcessInfo.processInfo.systemUptime - start
        let atOnce = await bytes()
        await pause(0.2)
        let later = await bytes()
        overlay.hide()
        report(without != nil && Set(without ?? Data()).count > 1, "The pattern is in the picture")
        report(without != nil && without == atOnce && without == later, "Clear panels leave no trace in it")
        report(shown <= 0.016, "They are put up within a frame", shown)
    }

    private static func pixels(of image: CGImage) -> Data? {
        guard let context = CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return context.data.map { Data(bytes: $0, count: image.width * image.height * 4) }
    }

    private static func tell(_ name: String) {
        DistributedNotificationCenter.default().postNotificationName(.init(testApp + "." + name), object: nil, userInfo: nil, deliverImmediately: true)
    }

    // MARK: A whole capture

    /// Times the steps on their way to the real overlay.
    private final class TimedOverlay: CaptureOverlayPresenting {
        let real: CaptureOverlayController
        var coveredAt = 0.0, shownAt = 0.0, hiddenAt = 0.0, hadKeyboardEarly = false
        init(_ real: CaptureOverlayController) { self.real = real }
        func cover(_ displays: [DisplaySnapshot]) {
            real.cover(displays)
            coveredAt = ProcessInfo.processInfo.systemUptime
        }
        var log = false
        func show(_ pictures: [FrozenDisplay]) {
            hadKeyboardEarly = real.hasKeyboard
            real.show(pictures)
            shownAt = ProcessInfo.processInfo.systemUptime
        }
        func setMode(_ mode: CaptureMachine.Mode) { real.setMode(mode) }
        func highlight(_ highlight: CaptureHighlight?) { real.highlight(highlight) }
        func magnify(_ focus: MagnifierFocus?) { real.magnify(focus) }
        func hide() { real.hide(); hiddenAt = ProcessInfo.processInfo.systemUptime }
    }

    /// Runs real captures with keys and pointer given to the overlay only. The clipboard and the
    /// folder are ones of our own.
    private static func checkSession() async {
        func now() -> Double { ProcessInfo.processInfo.systemUptime }
        func front() -> pid_t? { NSWorkspace.shared.frontmostApplication?.processIdentifier }
        let pasteboard = NSPasteboard(name: .init("app.arautils.livecheck"))
        pasteboard.clearContents()
        defer { pasteboard.releaseGlobally() }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("arautils-live-check-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let controller = CaptureOverlayController(), notices = CaptureNoticeController()
        let overlay = TimedOverlay(controller)
        let coordinator = CaptureCoordinator(
            screen: SystemScreen(), overlay: overlay, notices: notices, encoder: PNGEncoder(), clipboard: Clipboard(pasteboard),
            store: CaptureStore(standard: folder)
        )
        controller.allowPointer = { PrivateSymbols.allowPointerInBackground() }
        controller.connect(to: coordinator)
        controller.onKeyboardLost = { coordinator.interrupt() }
        func wait(_ condition: () -> Bool) async -> Bool {
            for _ in 0..<500 where !condition() { try? await Task.sleep(for: .milliseconds(5)) }
            return condition()
        }
        guard let display = ScreenFreezer.displays().first, let screen = NSScreen.screens.first else { return }

        let pattern = patternWindow(on: screen)
        defer { pattern.orderOut(nil) }
        await pause(0.3)
        let area = CGRect(x: pattern.frame.minX, y: screen.frame.maxY - pattern.frame.maxY, width: 300, height: 200)
        func look(_ rect: CGRect) async -> Data? {
            guard let frozen = try? await ScreenFreezer().freeze([display]).first,
                  let cut = frozen.image.cropping(to: SelectionGeometry.pixels(of: rect, on: display)) else { return nil }
            return pixels(of: cut)
        }
        let before = front(), reference = await look(area)

        // Ten times, as the first one loads things.
        var ready: [Double] = [], frozen: [Double] = []
        for _ in 1...10 {
            overlay.shownAt = 0
            let start = now()
            coordinator.trigger(.area)
            ready.append((overlay.coveredAt - start) * 1000)
            guard await wait({ overlay.shownAt > 0 }) else { return report(false, "The frozen picture appears") }
            frozen.append((overlay.shownAt - start) * 1000)
            await pause(0.05)
            controller.type(keyCode: 53, characters: "\u{1B}")
            if controller.isUp { return report(false, "Escape ends it") }
            await pause(0.15)
        }
        print("  – clicks are ours after \(ready.map { String(Int($0)) }.joined(separator: ", ")) ms")
        print("  – frozen picture after \(frozen.map { String(Int($0)) }.joined(separator: ", ")) ms")
        report(ready.sorted()[5] <= 16, "Clicks are ours within a frame (median)", ready.sorted()[5] / 1000)
        report(frozen.sorted()[5] <= 150, "The frozen picture appears within 150 ms (median)", frozen.sorted()[5] / 1000)
        report(true, "Escape ends it")

        var activations: [String] = []
        let names = [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didDeactivateApplicationNotification]
        let watchers = names.map { name in
            NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { note in
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                let line = "\(name.rawValue.replacingOccurrences(of: "NSWorkspaceDid", with: "")) \(app?.processIdentifier ?? 0)"
                MainActor.assumeIsolated { activations.append(line) }
            }
        }
        defer { watchers.forEach(NSWorkspace.shared.notificationCenter.removeObserver) }
        overlay.shownAt = 0
        overlay.log = true
        coordinator.trigger(.area)
        _ = await wait { overlay.shownAt > 0 }
        overlay.log = false
        await pause(0.2)
        report(!overlay.hadKeyboardEarly && controller.hasKeyboard, "The keyboard is taken with the picture, not before")
        print("  – macOS said: \(activations.isEmpty ? "nothing" : activations.joined(separator: ", ")); menu bar \(NSWorkspace.shared.menuBarOwningApplication?.processIdentifier ?? 0)")
        // AppKit calls this process active once its panel has the keyboard; macOS does not.
        report(
            front() == before && activations.isEmpty && NSWorkspace.shared.menuBarOwningApplication?.processIdentifier == before,
            "The app in front stays the active one, as macOS sees it"
        )
        print("  – before \(before ?? 0), now \(front() ?? 0), this process \(ProcessInfo.processInfo.processIdentifier)\(NSApp.isActive ? ", active" : "")")
        let dimmed = await look(area)
        report(dimmed != nil && dimmed != reference, "The frozen screen is dimmed")
        // The pointer stays where it is; the overlay covers it.
        CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: CGEvent(source: nil)?.location ?? .zero, mouseButton: .left)?.post(tap: .cghidEventTap)
        await pause(0.2)
        await photographPointer()
        let crosshair = NSCursor.currentSystem.map { $0.hotSpot == NSCursor.crosshair.hotSpot && $0.image.size == NSCursor.crosshair.image.size } ?? false
        report(crosshair, "The pointer is a crosshair")
        controller.type(keyCode: 49, characters: " ")
        await pause(0.1)
        let arrow = NSCursor.currentSystem.map { $0.hotSpot == NSCursor.arrow.hotSpot && $0.image.size == NSCursor.arrow.image.size } ?? false
        report(arrow, "Choosing a window, it is an arrow")
        controller.type(keyCode: 49, characters: " ")
        await pause(0.1)
        print("  – pointer: \(NSCursor.currentSystem.map { "\($0.image.size) at \($0.hotSpot)" } ?? "none"), crosshair \(NSCursor.crosshair.image.size) at \(NSCursor.crosshair.hotSpot), current \(NSCursor.current.image.size)")

        controller.type(keyCode: 0, characters: "a")
        controller.type(keyCode: 12, characters: "q", modifiers: .command)
        report(controller.isUp, "Other keys, and ⌘Q, do nothing")

        coordinator.pointerDown(at: area.origin, display: display.id)
        coordinator.pointerMoved(to: CGPoint(x: area.maxX, y: area.maxY))
        await pause(0.2)
        // Inside the edge there is nothing but the picture.
        report(await look(area) == reference, "The selection shows the frozen pixels at their place, undimmed")
        let released = now()
        coordinator.pointerUp(at: CGPoint(x: area.maxX, y: area.maxY))
        report(!controller.isUp && overlay.hiddenAt - released <= 0.016, "Releasing brings the live screen back within a frame", overlay.hiddenAt - released)
        await coordinator.settle()
        report(true, "The area is delivered", now() - released)
        let copied = pasteboard.data(forType: .png).flatMap(NSBitmapImageRep.init)
        report(copied?.cgImage.flatMap(pixels) == reference && reference != nil, "The clipboard has exactly these pixels")
        report(copied.map { abs($0.size.width - 300) < 0.1 && abs($0.size.height - 200) < 0.1 } ?? false, "They are pasted at 300 × 200 points")
        await pause(0.2)
        report(!controller.hasKeyboard && front() == before, "The keyboard goes back to the app in front")

        // The confirmation of this capture must not be in the next one.
        if let corner = notices.frame {
            let rect = CGRect(x: corner.minX, y: screen.frame.maxY - corner.maxY, width: corner.width, height: corner.height)
            // Something of our own behind it, which does not change.
            let backing = NSPanel(contentRect: corner.insetBy(dx: -8, dy: -8), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            backing.level = .floating
            backing.backgroundColor = .systemGreen
            backing.isReleasedWhenClosed = false
            backing.orderFrontRegardless()
            await pause(0.2)
            let with = await look(rect)
            for round in 1...5 {
                if notices.frame == nil { notices.show(.copied, preview: nil, on: display, thumbnail: nil) }
                await pause(0.1)
                let start = now()
                coordinator.trigger(.fullScreen)
                await coordinator.settle()
                _ = await wait { notices.frame != nil }
                if round == 1 { report(now() - start <= 0.6, "The full screen is captured and delivered", now() - start) }
                let image = pasteboard.data(forType: .png).flatMap(NSBitmapImageRep.init)?.cgImage
                let found = image?.cropping(to: SelectionGeometry.pixels(of: rect, on: display)).flatMap(pixels)
                // Colour conversion may move a value by a step or two.
                let isPlain = found.map(isPlainColour) ?? false
                report(isPlain && found != with, "The confirmation is not in the next capture (\(round) of 5)")
                if round == 1, let cut = image?.cropping(to: SelectionGeometry.pixels(of: rect, on: display)) {
                    // Only our own windows are in this part of the screen.
                    let url = URL(fileURLWithPath: ".build/live-check/corner.png", relativeTo: Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent())
                    try? NSBitmapImageRep(cgImage: cut).representation(using: .png, properties: [:])?.write(to: url)
                    print("  – plain \(isPlain), same as with it \(found == with), corner \(corner), visible \(screen.visibleFrame)")
                }
            }
            backing.orderOut(nil)
        } else {
            report(false, "A confirmation is shown")
        }

        coordinator.destination = .save
        let changes = pasteboard.changeCount
        coordinator.trigger(.fullScreen)
        _ = await wait { ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).count == 1 }
        await coordinator.settle()
        report(
            (try? FileManager.default.contentsOfDirectory(atPath: folder.path))?.first?.hasPrefix("Screenshot ") == true && pasteboard.changeCount == changes,
            "Only saved, there is a file and the clipboard is as it was"
        )
        _ = notices.dismiss()
    }

    /// The magnifier, selecting by keys, adjusting and the previous area, with keys handed to the
    /// real overlay. The pointer is really moved and put back afterwards.
    private static func checkPrecision() async {
        func now() -> Double { ProcessInfo.processInfo.systemUptime }
        let pasteboard = NSPasteboard(name: .init("app.arautils.livecheck.precision"))
        pasteboard.clearContents()
        defer { pasteboard.releaseGlobally() }
        let controller = CaptureOverlayController(), notices = CaptureNoticeController()
        let overlay = TimedOverlay(controller)
        let screenReader = SystemScreen()
        let coordinator = CaptureCoordinator(
            screen: screenReader, overlay: overlay, notices: notices, encoder: PNGEncoder(), clipboard: Clipboard(pasteboard),
            store: CaptureStore(standard: FileManager.default.temporaryDirectory)
        )
        controller.allowPointer = { PrivateSymbols.allowPointerInBackground() }
        controller.connect(to: coordinator)
        controller.onKeyboardLost = { coordinator.interrupt() }
        coordinator.showsMagnifier = true
        func wait(_ condition: () -> Bool) async -> Bool {
            for _ in 0..<500 where !condition() { try? await Task.sleep(for: .milliseconds(5)) }
            return condition()
        }
        guard let display = ScreenFreezer.displays().first, let screen = NSScreen.screens.first else { return }
        let pattern = patternWindow(on: screen)
        defer { pattern.orderOut(nil) }
        let pointerBefore = screenReader.pointer
        defer { CGWarpMouseCursorPosition(pointerBefore); CGAssociateMouseAndMouseCursorPosition(1) }
        await pause(0.3)
        let origin = CGPoint(x: pattern.frame.minX + 20.1, y: screen.frame.maxY - pattern.frame.maxY + 30.1)
        func arrow(_ code: UInt16, _ modifiers: NSEvent.ModifierFlags = []) {
            // The function key characters AppKit gives these keys.
            let character: [UInt16: Int] = [123: 0xF702, 124: 0xF703, 125: 0xF701, 126: 0xF700]
            controller.type(keyCode: code, characters: String(UnicodeScalar(character[code] ?? 0x20) ?? " "), modifiers: modifiers.union(.function))
        }
        func choose() async -> Bool {
            overlay.shownAt = 0
            CGWarpMouseCursorPosition(origin)
            CGAssociateMouseAndMouseCursorPosition(1)
            await pause(0.1)
            coordinator.trigger(.area)
            return await wait { overlay.shownAt > 0 }
        }

        // The magnifier must not slow the overlay down: without and with it, in turns.
        var without: [Double] = [], with: [Double] = []
        for round in 0..<20 {
            coordinator.showsMagnifier = round % 2 == 1
            overlay.shownAt = 0
            let start = now()
            coordinator.trigger(.area)
            guard await wait({ overlay.shownAt > 0 }) else { return report(false, "The frozen picture appears") }
            if round % 2 == 1 { with.append((overlay.shownAt - start) * 1000) } else { without.append((overlay.shownAt - start) * 1000) }
            await pause(0.05)
            controller.type(keyCode: 53, characters: "\u{1B}")
            await pause(0.15)
        }
        coordinator.showsMagnifier = true
        print("  – without the magnifier \(without.map { String(Int($0)) }.joined(separator: ", ")) ms")
        print("  – with it \(with.map { String(Int($0)) }.joined(separator: ", ")) ms")
        let medianWith = with.sorted()[5], medianWithout = without.sorted()[5]
        report(medianWith <= 150, "With the magnifier, the frozen picture appears within 150 ms (median)", medianWith / 1000)
        report(medianWith - medianWithout <= 8, "The magnifier adds at most 8 ms to it", (medianWith - medianWithout) / 1000)

        // Keys only: twenty pixels right, ten down, Return at each corner.
        let frozenPicture = try? await ScreenFreezer().freeze([display]).first
        guard await choose() else { return report(false, "The frozen picture appears") }
        await pause(0.2)
        var steps: [Double] = []
        // Where macOS has the pointer; NSEvent's answer waits for the next event.
        func realPointer() -> CGPoint { CGEvent(source: nil)?.location ?? .zero }
        // macOS keeps the pointer on whole points, so a point's worth of presses moves it by one.
        let start = realPointer()
        for _ in 0..<Int(display.scale) { arrow(124) }
        let moved = realPointer()
        report(moved.x - start.x == 1 && moved.y == start.y, "→ moves the real pointer, a point every \(Int(display.scale)) presses")
        print("  – pointer \(start) → \(moved)")
        controller.type(keyCode: 36, characters: "\r")
        for _ in 1..<20 {
            let begin = now()
            arrow(124)
            steps.append((now() - begin) * 1000)
        }
        arrow(125, .shift)
        await pause(0.1)
        controller.type(keyCode: 36, characters: "\r")
        report(steps.sorted()[steps.count / 2] <= 8, "An arrow key moves the pointer and the magnifier within 8 ms (median)", steps.sorted()[steps.count / 2] / 1000)
        await coordinator.settle()
        let copied = pasteboard.data(forType: .png).flatMap(NSBitmapImageRep.init)
        // From the pixel after the start to nineteen further, and ten down: 20 × 11, corners included.
        report(copied.map { $0.pixelsWide == 20 && $0.pixelsHigh == 11 } ?? false, "A selection by keys has both corner pixels and no more")
        print("  – \(copied.map { "\($0.pixelsWide) × \($0.pixelsHigh) pixels" } ?? "nothing")")
        // Cut from the frozen picture, where the magnifier never is.
        // Cut from a picture taken without the overlay, where the area remembered says.
        if let copied, let first = frozenPicture, let cgImage = copied.cgImage, let area = coordinator.previousArea {
            let rect = area.rect.offsetBy(dx: display.frame.minX, dy: display.frame.minY)
            let cut = first.image.cropping(to: SelectionGeometry.pixels(of: rect, on: display))
            report(cut.flatMap(pixels) == pixels(of: cgImage), "The capture has the frozen pixels, and no magnifier")
            print("  – area \(rect), \(cut.map { "\($0.width) × \($0.height)" } ?? "no cut")")
        }

        // Adjusting: release keeps it, ⌥→ widens it by a pixel, Return captures.
        coordinator.adjustsBeforeCapturing = true
        guard await choose() else { return report(false, "The frozen picture appears") }
        await pause(0.2)
        controller.type(keyCode: 36, characters: "\r")
        for _ in 1...10 { arrow(124) }
        arrow(125, .shift)
        controller.type(keyCode: 36, characters: "\r")
        await pause(0.1)
        report(controller.isUp, "With adjusting on, the selection stays after Return")
        let changes = pasteboard.changeCount
        arrow(124, .option)
        arrow(126)
        await pause(0.1)
        report(pasteboard.changeCount == changes && controller.isUp, "Keys adjust it without capturing")
        controller.type(keyCode: 36, characters: "\r")
        await coordinator.settle()
        let adjusted = pasteboard.data(forType: .png).flatMap(NSBitmapImageRep.init)
        report(adjusted.map { $0.pixelsWide == 12 && $0.pixelsHigh == 11 } ?? false, "⌥→ widened it by one pixel, then Return captured it")
        print("  – \(adjusted.map { "\($0.pixelsWide) × \($0.pixelsHigh) pixels" } ?? "nothing")")
        coordinator.adjustsBeforeCapturing = false

        // The same area again, without an overlay.
        let previousCount = pasteboard.changeCount
        let begin = now()
        coordinator.trigger(.previousArea)
        report(!controller.isUp, "The previous area needs no overlay")
        await coordinator.settle()
        _ = await wait { pasteboard.changeCount != previousCount }
        let again = pasteboard.data(forType: .png).flatMap(NSBitmapImageRep.init)
        report(again.map { $0.pixelsWide == 12 && $0.pixelsHigh == 11 } ?? false, "The previous area is captured again", now() - begin)
        report(now() - begin <= 0.3, "Within 300 ms", now() - begin)
        _ = notices.dismiss()
    }

    /// The picture in the corner with the real pointer: hover, Save, Delete, and dragging onto a
    /// window of its own. Moves the pointer and puts it back. Delete puts one small file in the Trash.
    private static func checkThumbnail() async {
        func now() -> Double { ProcessInfo.processInfo.systemUptime }
        func front() -> pid_t? { NSWorkspace.shared.frontmostApplication?.processIdentifier }
        let pasteboard = NSPasteboard(name: .init("app.arautils.livecheck.thumbnail"))
        pasteboard.clearContents()
        defer { pasteboard.releaseGlobally() }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("arautils-thumbnail-\(UUID().uuidString)")
        let dropped = FileManager.default.temporaryDirectory.appendingPathComponent("arautils-dropped-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: dropped, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: folder)
            try? FileManager.default.removeItem(at: dropped)
        }
        let controller = CaptureOverlayController(), notices = CaptureNoticeController()
        let coordinator = CaptureCoordinator(
            screen: SystemScreen(), overlay: controller, notices: notices, encoder: PNGEncoder(), clipboard: Clipboard(pasteboard),
            store: CaptureStore(standard: folder)
        )
        controller.allowPointer = { PrivateSymbols.allowPointerInBackground() }
        controller.connect(to: coordinator)
        notices.allowPointer = { PrivateSymbols.allowPointerInBackground() }
        notices.connect(to: coordinator)
        var dragLog: [String] = []
        let began = now()
        notices.onDragging = {
            dragLog.append("\($0 ? "began" : "ended") at \(Int((now() - began) * 1000))")
            $0 ? HotkeyCenter.shared.beginOwnDrag() : HotkeyCenter.shared.endOwnDrag()
        }
        let previousDropped = notices.onDropped, previousGone = notices.onGone
        notices.onDropped = { dragLog.append("dropped at \(Int((now() - began) * 1000))"); previousDropped?() }
        notices.onGone = { dragLog.append("gone at \(Int((now() - began) * 1000))"); previousGone?() }
        func wait(_ condition: () -> Bool) async -> Bool {
            for _ in 0..<500 where !condition() { try? await Task.sleep(for: .milliseconds(2)) }
            return condition()
        }
        guard let display = ScreenFreezer.displays().first, let screen = NSScreen.screens.first else { return }
        let height = screen.frame.height
        func global(_ point: NSPoint) -> CGPoint { CGPoint(x: point.x, y: height - point.y) }
        let events = CGEventSource(stateID: .hidSystemState)
        func post(_ type: CGEventType, at point: CGPoint) {
            CGEvent(mouseEventSource: events, mouseType: type, mouseCursorPosition: point, mouseButton: .left)?.post(tap: .cghidEventTap)
        }
        func click(_ action: ThumbnailAction) async -> Bool {
            guard let frame = notices.frame(of: action) else { return false }
            let point = global(NSPoint(x: frame.midX, y: frame.midY))
            post(.mouseMoved, at: point)
            await pause(0.1)
            post(.leftMouseDown, at: point)
            post(.leftMouseUp, at: point)
            return true
        }
        let pointerBefore = CGEvent(source: nil)?.location ?? .zero
        defer { CGWarpMouseCursorPosition(pointerBefore); CGAssociateMouseAndMouseCursorPosition(1) }
        // Away from the corner to begin with.
        CGWarpMouseCursorPosition(CGPoint(x: screen.frame.midX, y: height / 2))
        func capture() async -> Bool {
            coordinator.trigger(.area)
            _ = await wait { controller.isUp }
            await pause(0.3)
            let origin = CGPoint(x: display.frame.midX, y: display.frame.midY)
            coordinator.pointerDown(at: origin, display: display.id)
            coordinator.pointerMoved(to: CGPoint(x: origin.x + 40, y: origin.y + 30))
            coordinator.pointerUp(at: CGPoint(x: origin.x + 40, y: origin.y + 30))
            await coordinator.settle()
            return await wait { notices.frame != nil }
        }
        func files(_ url: URL) -> [String] { (try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? [] }

        guard await capture(), let frame = notices.frame else { return report(false, "The picture of a capture appears in the corner") }
        report(!notices.showsButtons && notices.isWaiting, "At first it shows its line and waits to go")
        let posted = now()
        post(.mouseMoved, at: global(NSPoint(x: frame.midX, y: frame.midY)))
        let hovered = await wait { notices.showsButtons }
        report(hovered && now() - posted <= 0.016 * 2, "The pointer on it shows the buttons within a frame or two", now() - posted)
        report(!notices.isWaiting && notices.frame == frame, "It stops waiting, and keeps its size and place")
        var left: Double?
        for _ in 0..<Int((Tokens.Motion.thumbnail + 0.5) * 20) where left == nil {
            await pause(0.05)
            if !notices.showsButtons { left = now() - posted }
        }
        if let left {
            let pointer = NSEvent.mouseLocation
            let windows = (CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []).filter {
                (($0[kCGWindowBounds as String] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) })?.contains(global(pointer)) == true
            }.prefix(3).map { "\($0[kCGWindowOwnerName as String] ?? "?") layer \($0[kCGWindowLayer as String] ?? "?")" }
            print("  – the buttons went after \(Int(left * 1000)) ms; pointer \(pointer), panel \(frame), on top: \(windows)")
        }
        report(notices.frame != nil && left == nil, "It stays while the pointer is on it")

        var activations: [String] = []
        let watchers = [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didDeactivateApplicationNotification].map { name in
            NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { activations.append(name.rawValue) }
            }
        }
        defer { watchers.forEach(NSWorkspace.shared.notificationCenter.removeObserver) }
        let before = front()
        guard await click(.save) else { return report(false, "Save is offered for a capture that was only copied") }
        let clicked = now()
        let saved = await wait { files(folder).count == 1 }
        report(saved && now() - clicked <= 0.1, "Save writes the file within 100 ms", now() - clicked)
        await pause(0.2)
        report(front() == before && activations.isEmpty, "The app in front stays active")
        report(notices.frame(of: .showInFinder) != nil && notices.frame(of: .save) == nil, "Show in Finder takes the place of Save")
        let name = files(folder).first ?? ""
        _ = await click(.delete)
        await coordinator.settle()
        report(await wait { files(folder).isEmpty } && notices.frame == nil, "Delete moves the file to the Trash and the picture goes")
        report(pasteboard.data(forType: .png) == nil, "Delete empties the clipboard that still held it")

        // A window of its own that takes files, in the middle of the screen.
        let target = DropPanel(NSRect(x: screen.frame.midX - 150, y: screen.frame.midY - 100, width: 300, height: 200), into: dropped)
        defer { target.orderOut(nil) }
        target.orderFrontRegardless()
        CGWarpMouseCursorPosition(CGPoint(x: screen.frame.midX, y: height / 2 + 150))
        guard await capture(), let picture = notices.frame(of: nil) else { return report(false, "A second capture appears in the corner") }
        let start = global(NSPoint(x: picture.midX, y: picture.midY))
        func drag(to end: CGPoint) async {
            post(.mouseMoved, at: start)
            await pause(0.15)
            post(.leftMouseDown, at: start)
            for step in 1...20 {
                let t = CGFloat(step) / 20
                post(.leftMouseDragged, at: CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t))
                await pause(0.02)
            }
            await pause(0.2)
        }
        // Drags that should end in nothing are let go over this window of its own, which takes
        // nothing: never over another app's window, which might take the picture.
        let aside = CGPoint(x: start.x - 60, y: start.y - 60)
        let shield = NSPanel(
            contentRect: NSRect(x: aside.x - 100, y: height - aside.y - 100, width: 200, height: 200),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        shield.level = .floating
        shield.isReleasedWhenClosed = false
        shield.backgroundColor = .systemGray
        shield.orderFrontRegardless()
        defer { shield.orderOut(nil) }
        await pause(0.2)

        // A shortcut of this process pressed during its own drag, as the switcher's ⌥⇥ would be.
        var fired: [Double] = []
        let combo = KeyCombo(keyCode: 105, modifiers: [.control, .option, .command])
        let hotkey = HotkeyCenter.shared.register(combo) { _ in fired.append(now()) }
        await drag(to: aside)
        let pressed = now()
        let ownKeys = CGEventSource(stateID: .privateState)
        for down in [true, false] {
            let key = CGEvent(keyboardEventSource: ownKeys, virtualKey: 105, keyDown: down)
            key?.flags = [.maskControl, .maskAlternate, .maskCommand]
            key?.post(tap: .cghidEventTap)
        }
        await pause(0.5)
        let duringDrag = fired.first.map { $0 - pressed }
        CGEvent(keyboardEventSource: events, virtualKey: 53, keyDown: true)?.post(tap: .cghidEventTap)
        CGEvent(keyboardEventSource: events, virtualKey: 53, keyDown: false)?.post(tap: .cghidEventTap)
        await pause(0.2)
        post(.leftMouseUp, at: aside)
        await pause(0.5)
        hotkey.map(HotkeyCenter.shared.unregister)
        print("  – shortcut pressed during the corner's drag: \(hotkey == nil ? "not registered" : duringDrag.map { "heard after \(Int($0 * 1000)) ms" } ?? (fired.isEmpty ? "never heard" : "heard only after the drag, \(Int((fired[0] - pressed) * 1000)) ms"))")
        report(duringDrag != nil, "A shortcut works during a drag from the corner, as the switcher needs")

        // Cancelled: Escape, and let go where it began.
        await drag(to: aside)
        CGEvent(keyboardEventSource: events, virtualKey: 53, keyDown: true)?.post(tap: .cghidEventTap)
        CGEvent(keyboardEventSource: events, virtualKey: 53, keyDown: false)?.post(tap: .cghidEventTap)
        await pause(0.2)
        post(.leftMouseUp, at: aside)
        await pause(0.5)
        print("  – drags: \(dragLog.joined(separator: ", ")); now \(Int((now() - began) * 1000))")
        print("  – after cancelling: picture \(notices.frame != nil ? "there" : "gone"), dropped \(files(dropped)), folder \(files(folder))")
        report(notices.frame != nil && files(dropped).isEmpty && files(folder).isEmpty, "A cancelled drag writes nothing and the picture stays")

        let end = global(NSPoint(x: target.frame.midX, y: target.frame.midY))
        await drag(to: end)
        let released = now()
        post(.leftMouseUp, at: end)
        let arrived = await wait { files(dropped).count == 1 }
        print("  – dropped: \(files(dropped)), in the folder: \(files(folder)), it was saved as \(name)")
        report(arrived && files(dropped).first?.hasPrefix("Screenshot ") == true, "Dropped, it arrives as a file named like a capture", now() - released)
        report(files(folder).isEmpty, "Nothing is written anywhere else")
        report(await wait { notices.frame == nil }, "After the drop the picture goes")
    }

    /// Pins a capture from the corner's button and lives with it: clicks, scrolls and keys go only to
    /// the pin and the corner.
    private static func checkPin() async {
        func now() -> Double { ProcessInfo.processInfo.systemUptime }
        func front() -> pid_t? { NSWorkspace.shared.frontmostApplication?.processIdentifier }
        let pasteboard = NSPasteboard(name: .init("app.arautils.livecheck.pin"))
        pasteboard.clearContents()
        defer { pasteboard.releaseGlobally() }
        let controller = CaptureOverlayController(), notices = CaptureNoticeController(), pins = PinController()
        let coordinator = CaptureCoordinator(
            screen: SystemScreen(), overlay: controller, notices: notices, encoder: PNGEncoder(), clipboard: Clipboard(pasteboard),
            store: CaptureStore(standard: FileManager.default.temporaryDirectory)
        )
        coordinator.pins = pins
        let copies = Clipboard(pasteboard)
        pins.onCopy = { _ = copies.write(png: $0) }
        pins.allowPointer = { PrivateSymbols.allowPointerInBackground() }
        controller.allowPointer = { PrivateSymbols.allowPointerInBackground() }
        controller.connect(to: coordinator)
        notices.allowPointer = { PrivateSymbols.allowPointerInBackground() }
        notices.connect(to: coordinator)
        defer {
            pins.closeAll()
            _ = notices.dismiss()
        }
        func wait(_ condition: () -> Bool) async -> Bool {
            for _ in 0..<500 where !condition() { try? await Task.sleep(for: .milliseconds(2)) }
            return condition()
        }
        guard let display = ScreenFreezer.displays().first, let screen = NSScreen.screens.first else { return }
        let height = screen.frame.height
        func global(_ point: NSPoint) -> CGPoint { CGPoint(x: point.x, y: height - point.y) }
        // A source of its own, with no modifiers: the system's shared one carries whatever modifiers
        // other posted events left behind, and a ⌃-click is a right click.
        let events = CGEventSource(stateID: .privateState)
        func post(_ type: CGEventType, at point: CGPoint) {
            let event = CGEvent(mouseEventSource: events, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
            event?.flags = []
            event?.post(tap: .cghidEventTap)
        }
        // To AraUtils alone: keys posted to the system go to the app in front when the pin does not
        // get them. Whether the system routes them to the pin is a check by hand.
        let pid = ProcessInfo.processInfo.processIdentifier
        func key(_ code: CGKeyCode, command: Bool = false) {
            for down in [true, false] {
                let event = CGEvent(keyboardEventSource: events, virtualKey: code, keyDown: down)
                event?.flags = command ? .maskCommand : []
                event?.postToPid(pid)
            }
        }
        let pointerBefore = CGEvent(source: nil)?.location ?? .zero
        defer { CGWarpMouseCursorPosition(pointerBefore); CGAssociateMouseAndMouseCursorPosition(1) }
        CGWarpMouseCursorPosition(CGPoint(x: screen.frame.midX, y: height / 2 - 200))
        let area = CGRect(x: display.frame.midX, y: display.frame.midY, width: 160, height: 100)
        func captureAndPin() async -> Bool {
            coordinator.trigger(.area)
            _ = await wait { controller.isUp }
            await pause(0.3)
            coordinator.pointerDown(at: area.origin, display: display.id)
            coordinator.pointerMoved(to: CGPoint(x: area.maxX, y: area.maxY))
            coordinator.pointerUp(at: CGPoint(x: area.maxX, y: area.maxY))
            await coordinator.settle()
            guard await wait({ notices.frame != nil }), let button = notices.frame(of: .pin) else { return false }
            let point = global(NSPoint(x: button.midX, y: button.midY))
            post(.mouseMoved, at: point)
            _ = await wait { notices.showsButtons }
            await pause(0.1)
            let count = pins.count
            post(.leftMouseDown, at: point)
            post(.leftMouseUp, at: point)
            return await wait { pins.count > count }
        }

        let before = front()
        guard await captureAndPin(), let frame = pins.frames.first else { return report(false, "Pin in the corner pins the capture") }
        let expected = NSRect(x: area.minX, y: height - area.maxY, width: area.width, height: area.height)
        print("  – pinned at \(frame), captured at \(expected)")
        report(frame == expected, "It stands where it was captured, at its size")
        report(notices.frame == nil, "The picture left the corner")
        report(front() == before, "The app in front stays in front")

        let middle = global(NSPoint(x: frame.midX, y: frame.midY))
        post(.mouseMoved, at: middle)
        report(await wait { pins.showsClose(0) }, "The pointer on it shows its close button")
        let scrolled = now()
        CGEvent(scrollWheelEvent2Source: events, units: .pixel, wheelCount: 1, wheel1: -30, wheel2: 0, wheel3: 0)?.post(tap: .cghidEventTap)
        let resized = await wait { pins.frames.first.map { $0.width < frame.width } ?? false }
        report(resized && now() - scrolled <= 0.05, "Scrolling makes it smaller at once", now() - scrolled)

        post(.leftMouseDown, at: middle)
        post(.leftMouseUp, at: middle)
        report(await wait { pins.isKey(0) } && front() == before, "Clicked, it takes the keyboard and the app in front stays")
        pasteboard.clearContents()
        let change = pasteboard.changeCount
        key(8, command: true)
        report(await wait { pasteboard.changeCount != change }, "⌘C copies the capture")
        let copied = pasteboard.data(forType: .png).flatMap { NSBitmapImageRep(data: $0) }
        print("  – copied \(copied?.pixelsWide ?? 0) × \(copied?.pixelsHigh ?? 0) pixels")
        report(copied?.pixelsWide == Int(area.width * display.scale), "At its full size")
        key(29, command: true)
        report(await wait { pins.frames.first?.width == frame.width }, "⌘0 brings back its size")
        let keyBefore = pins.isKey(0)
        key(53)
        let closed = await wait { pins.count == 0 }
        print("  – before Escape the pin had the keyboard: \(keyBefore); after: \(pins.count) pin(s), front \(String(describing: front())) was \(String(describing: before))")
        report(closed && front() == before, "Escape closes it, and the app in front stays")

        _ = await captureAndPin()
        _ = await captureAndPin()
        let two = pins.frames
        report(two.count == 2 && two[1].minX == two[0].minX + 24 && two[1].maxY == two[0].maxY - 24, "A second pin of the same place stands lower and to the right")
        if let close = pins.closeButton(of: 1) {
            let point = global(NSPoint(x: close.midX, y: close.midY))
            post(.mouseMoved, at: point)
            await pause(0.1)
            post(.leftMouseDown, at: point)
            post(.leftMouseUp, at: point)
        }
        report(await wait { pins.count == 1 }, "Its close button closes it")
        pins.closeAll()
        report(pins.count == 0, "Close All Pins closes the rest")
    }

    /// Opens a full-screen capture from the corner, draws on it in its own window, and gets the result
    /// out. Pointer and keys go only to AraUtils' windows; the app in front is brought back at the end.
    private static func checkEditor() async {
        func now() -> Double { ProcessInfo.processInfo.systemUptime }
        let pasteboard = NSPasteboard(name: .init("app.arautils.livecheck.editor"))
        pasteboard.clearContents()
        defer { pasteboard.releaseGlobally() }
        let controller = CaptureOverlayController(), notices = CaptureNoticeController(), editors = CaptureEditorController()
        let clipboard = Clipboard(pasteboard)
        let coordinator = CaptureCoordinator(
            screen: SystemScreen(), overlay: controller, notices: notices, encoder: PNGEncoder(), clipboard: clipboard,
            store: CaptureStore(standard: FileManager.default.temporaryDirectory)
        )
        coordinator.editor = editors
        editors.onCopy = { picture in
            guard let png = await PNGEncoder().encode(picture, pixels: nil)?.png else { return false }
            return clipboard.write(png: png) != nil
        }
        editors.onDone = { coordinator.deliverEdited($0, display: $1) }
        controller.connect(to: coordinator)
        notices.allowPointer = { PrivateSymbols.allowPointerInBackground() }
        notices.connect(to: coordinator)
        let before = NSWorkspace.shared.frontmostApplication
        defer {
            editors.windows.forEach { $0.orderOut(nil) }
            _ = notices.dismiss()
            before?.activate()
        }
        func wait(_ condition: () -> Bool) async -> Bool {
            for _ in 0..<1000 where !condition() { try? await Task.sleep(for: .milliseconds(2)) }
            return condition()
        }
        guard let screen = NSScreen.screens.first else { return }
        let height = screen.frame.height
        func global(_ point: NSPoint) -> CGPoint { CGPoint(x: point.x, y: height - point.y) }
        // A source of its own, with no modifiers: the system's shared one carries whatever modifiers
        // other posted events left behind, and a ⌃-click is a right click.
        let events = CGEventSource(stateID: .privateState)
        func post(_ type: CGEventType, at point: CGPoint) {
            let event = CGEvent(mouseEventSource: events, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
            event?.flags = []
            event?.post(tap: .cghidEventTap)
        }
        let pid = ProcessInfo.processInfo.processIdentifier
        func key(_ code: CGKeyCode, command: Bool = false) {
            for down in [true, false] {
                let event = CGEvent(keyboardEventSource: events, virtualKey: code, keyDown: down)
                event?.flags = command ? .maskCommand : []
                event?.postToPid(pid)
            }
        }
        let pointerBefore = CGEvent(source: nil)?.location ?? .zero
        defer { CGWarpMouseCursorPosition(pointerBefore); CGAssociateMouseAndMouseCursorPosition(1) }
        CGWarpMouseCursorPosition(CGPoint(x: screen.frame.midX, y: height / 2))
        func clickPicture() async -> Double? {
            guard await wait({ notices.frame != nil }), let picture = notices.frame(of: nil) else { return nil }
            let point = global(NSPoint(x: picture.midX, y: picture.midY))
            post(.mouseMoved, at: point)
            await pause(0.15)
            let count = editors.windows.count
            post(.leftMouseDown, at: point)
            let clicked = now()
            post(.leftMouseUp, at: point)
            guard await wait({ editors.windows.count > count }) else { return nil }
            return now() - clicked
        }
        /// Drags across the canvas between two places given as shares of it, as a person would.
        func drag(_ from: CGPoint, _ to: CGPoint, in index: Int) async {
            guard let (canvas, _) = editors.canvas(of: index) else { return }
            func at(_ share: CGPoint) -> CGPoint { global(NSPoint(x: canvas.minX + canvas.width * share.x, y: canvas.maxY - canvas.height * share.y)) }
            post(.mouseMoved, at: at(from))
            await pause(0.05)
            post(.leftMouseDown, at: at(from))
            for step in 1...30 {
                let t = CGFloat(step) / 30
                post(.leftMouseDragged, at: at(CGPoint(x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t)))
                await pause(0.008)
            }
            post(.leftMouseUp, at: at(to))
            await pause(0.1)
        }

        coordinator.trigger(.fullScreen)
        await coordinator.settle()
        guard let opened = await clickPicture() else { return report(false, "A click on the picture in the corner opens the editor") }
        report(opened <= 0.15, "A click on the picture opens the editor within 150 ms", opened)
        report(notices.frame == nil, "The picture left the corner")
        await pause(0.3)
        _ = editors.takeDrawTimes()
        await drag(CGPoint(x: 0.2, y: 0.2), CGPoint(x: 0.4, y: 0.35), in: 0)
        let times = editors.takeDrawTimes().sorted()
        let median = times.isEmpty ? 1 : times[times.count / 2]
        print("  – \(times.count) drawings, median \(Int(median * 1000)) ms, slowest \(Int((times.last ?? 0) * 1000)) ms")
        let first = editors.marks(of: 0).first
        if case .pen(let points, _, _)? = first {
            report(editors.marks(of: 0).count == 1 && points.count > 10, "The pen is chosen at first and follows the drag")
        } else {
            report(false, "The pen is chosen at first and follows the drag")
        }
        report(median <= 0.016, "Drawing while dragging takes less than a frame (median)", median)
        editors.choose(.cover, in: 0)
        await drag(CGPoint(x: 0.55, y: 0.55), CGPoint(x: 0.75, y: 0.7), in: 0)
        guard case .cover(let covered, let fill)? = editors.marks(of: 0).last else { return report(false, "Dragging with the cover adds a cover") }
        // The added tools, chosen by their keys.
        key(4)
        await pause(0.1)
        report(editors.tools(of: 0)?.chosen == .highlighter && editors.tools(of: 0)?.shown.contains(.highlighter) == true, "H chooses the highlighter, and the pen's button shows it")
        await drag(CGPoint(x: 0.1, y: 0.8), CGPoint(x: 0.3, y: 0.8), in: 0)
        if case .highlighter? = editors.marks(of: 0).last { report(true, "Dragging with the highlighter adds a highlight") } else { report(false, "Dragging with the highlighter adds a highlight") }
        key(1)
        await pause(0.1)
        _ = editors.takeDrawTimes()
        await drag(CGPoint(x: 0.05, y: 0.05), CGPoint(x: 0.5, y: 0.5), in: 0)
        let spotlightTimes = editors.takeDrawTimes().sorted()
        if case .spotlight? = editors.marks(of: 0).last { report(true, "S chooses the spotlight, and a drag adds one") } else { report(false, "S chooses the spotlight, and a drag adds one") }
        key(7)
        await pause(0.1)
        _ = editors.takeDrawTimes()
        await drag(CGPoint(x: 0.6, y: 0.1), CGPoint(x: 0.9, y: 0.3), in: 0)
        let pixelateTimes = editors.takeDrawTimes().sorted()
        guard case .pixelate(let pixelated)? = editors.marks(of: 0).last else { return report(false, "X chooses pixelate, and a drag adds a pixelated area") }
        report(true, "X chooses pixelate, and a drag adds a pixelated area")
        let annotationMedian = (spotlightTimes + pixelateTimes).sorted().dropFirst((spotlightTimes.count + pixelateTimes.count) / 2).first ?? 1
        print("  – spotlight and pixelate: \(spotlightTimes.count + pixelateTimes.count) drawings, median \(Int(annotationMedian * 1000)) ms, slowest \(Int(max(spotlightTimes.last ?? 0, pixelateTimes.last ?? 0) * 1000)) ms")
        report(annotationMedian <= 0.016, "Drawing a spotlight or pixelating takes less than a frame (median)", annotationMedian)
        key(45)
        await pause(0.1)
        await drag(CGPoint(x: 0.2, y: 0.6), CGPoint(x: 0.2, y: 0.6), in: 0)
        await drag(CGPoint(x: 0.3, y: 0.6), CGPoint(x: 0.3, y: 0.6), in: 0)
        let steps = editors.marks(of: 0).compactMap { if case .step(let number, _, _, _) = $0 { number } else { nil } }
        report(steps == [1, 2], "N chooses steps, and two clicks number them 1 and 2")
        // Past the bottom edge: a narrower window leaves room above and below the picture.
        if let window = editors.windows.first, let before = editors.canvas(of: 0)?.size {
            window.setContentSize(NSSize(width: window.contentLayoutRect.width * 0.7, height: window.contentLayoutRect.height))
            await pause(0.2)
            editors.choose(.pen, in: 0)
            await drag(CGPoint(x: 0.3, y: 0.9), CGPoint(x: 0.5, y: 1.08), in: 0)
            let after = editors.canvas(of: 0)?.size ?? .zero
            print("  – frame \(Int(before.width)) × \(Int(before.height)) → \(Int(after.width)) × \(Int(after.height))")
            report(after.height > before.height + 10 && after.width == before.width, "A pen line past the bottom edge makes the picture taller")
        }

        pasteboard.clearContents()
        let change = pasteboard.changeCount
        let done = now()
        editors.done(0)
        let copied = await wait { pasteboard.changeCount != change }
        report(copied && now() - done <= 0.3, "Done puts the edited capture on the clipboard within 300 ms", now() - done)
        report(await wait { editors.windows.isEmpty }, "Done closes the editor")
        report(await wait { notices.frame != nil }, "The corner shows the edited capture")
        if let png = pasteboard.data(forType: .png), let bitmap = NSBitmapImageRep(data: png) {
            let scale = CGFloat(bitmap.pixelsWide) / screen.frame.width
            let inside = covered.insetBy(dx: 1, dy: 1)
            var colours = Set<String>()
            for y in stride(from: inside.minY, to: inside.maxY, by: 3) {
                for x in stride(from: inside.minX, to: inside.maxX, by: 3) {
                    guard let colour = bitmap.colorAt(x: Int(x * scale), y: Int(y * scale))?.usingColorSpace(.sRGB) else { continue }
                    colours.insert("\(Int(colour.redComponent * 255)) \(Int(colour.greenComponent * 255)) \(Int(colour.blueComponent * 255))")
                }
            }
            print("  – under the cover: \(colours.sorted().prefix(4)), fill \(Int(fill.red * 255)) \(Int(fill.green * 255)) \(Int(fill.blue * 255))")
            report(colours.count == 1, "Under the cover there is one colour and nothing of the screen")
            // The first block of the pixelated area: one colour.
            var block = Set<String>()
            for y in stride(from: pixelated.minY + 1, to: pixelated.minY + 11, by: 2) {
                for x in stride(from: pixelated.minX + 1, to: pixelated.minX + 11, by: 2) {
                    guard let colour = bitmap.colorAt(x: Int(x * scale), y: Int(y * scale))?.usingColorSpace(.sRGB) else { continue }
                    block.insert("\(Int(colour.redComponent * 255)) \(Int(colour.greenComponent * 255)) \(Int(colour.blueComponent * 255))")
                }
            }
            report(block.count == 1, "A pixelated block in the result is one colour")
            let corner = bitmap.colorAt(x: 1, y: bitmap.pixelsHigh - 2)
            print("  – result \(bitmap.pixelsWide) × \(bitmap.pixelsHigh), corner of the room alpha \(corner?.alphaComponent ?? -1)")
            report(CGFloat(bitmap.pixelsHigh) > screen.frame.height * scale + 10 && corner?.alphaComponent == 0, "The result has the room, and it is clear")
        } else {
            report(false, "The clipboard holds a PNG")
        }

        guard await clickPicture() != nil else { return report(false, "The edited capture opens again") }
        await pause(0.3)
        await drag(CGPoint(x: 0.3, y: 0.3), CGPoint(x: 0.5, y: 0.5), in: 0)
        key(13, command: true)
        report(await wait { editors.isAsking(0) }, "⌘W with changes asks first")
        editors.answer(.alertThirdButtonReturn, in: 0)
        await pause(0.2)
        report(editors.windows.count == 1 && editors.marks(of: 0).count == 1, "Cancel keeps the editor and the arrow")
        key(13, command: true)
        _ = await wait { editors.isAsking(0) }
        editors.answer(.alertSecondButtonReturn, in: 0)
        report(await wait { editors.windows.isEmpty }, "Don't Copy closes it")
    }

    /// Reads windows of its own: twenty lines of known text, a QR code, a plain colour.
    private static func checkText() async {
        func now() -> Double { ProcessInfo.processInfo.systemUptime }
        let pasteboard = NSPasteboard(name: .init("app.arautils.livecheck.text"))
        pasteboard.clearContents()
        defer { pasteboard.releaseGlobally() }
        let controller = CaptureOverlayController(), notices = CaptureNoticeController()
        let coordinator = CaptureCoordinator(
            screen: SystemScreen(), overlay: controller, notices: notices, encoder: PNGEncoder(), clipboard: Clipboard(pasteboard),
            store: CaptureStore(standard: FileManager.default.temporaryDirectory), reader: VisionReader()
        )
        controller.allowPointer = { PrivateSymbols.allowPointerInBackground() }
        controller.connect(to: coordinator)
        guard let display = ScreenFreezer.displays().first, let screen = NSScreen.screens.first else { return }
        defer { _ = notices.dismiss() }
        func wait(_ condition: () -> Bool) async -> Bool {
            for _ in 0..<1500 where !condition() { try? await Task.sleep(for: .milliseconds(2)) }
            return condition()
        }
        let lines = (1...20).map { "Line \($0) of the AraUtils text check, number \($0 * 7919)" }
        let frame = NSRect(x: screen.frame.midX - 300, y: screen.frame.midY - 200, width: 600, height: 400)
        func read(_ view: NSView, waitingFor change: Bool = true) async -> (String?, Double) {
            let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            panel.level = .popUpMenu
            panel.isReleasedWhenClosed = false
            panel.contentView = view
            panel.orderFrontRegardless()
            defer { panel.orderOut(nil) }
            await pause(0.3)
            pasteboard.clearContents()
            pasteboard.setString("before", forType: .string)
            let changes = pasteboard.changeCount
            coordinator.trigger(.text)
            _ = await wait { controller.isUp }
            await pause(0.4)
            let top = CGPoint(x: frame.minX, y: screen.frame.maxY - frame.maxY)
            coordinator.pointerDown(at: top, display: display.id)
            coordinator.pointerMoved(to: CGPoint(x: top.x + frame.width, y: top.y + frame.height))
            let released = now()
            coordinator.pointerUp(at: CGPoint(x: top.x + frame.width, y: top.y + frame.height))
            await coordinator.settle()
            let took = now() - released
            if change { _ = await wait { pasteboard.changeCount != changes } }
            await pause(0.2)
            return (pasteboard.string(forType: .string), took)
        }

        // The first reading also loads Vision's models.
        let (_, first) = await read(TextLinesView(lines))
        print("  – first reading after \(Int(first * 1000)) ms")
        let (text, took) = await read(TextLinesView(lines))
        let got = text?.components(separatedBy: "\n") ?? []
        print("  – read \(got.count) lines in \(Int(took * 1000)) ms; first \"\(got.first ?? "")\", last \"\(got.last ?? "")\"")
        report(got == lines, "Twenty lines are copied exactly, in order")
        report(took <= 1, "Within a second of letting go", took)
        report(notices.frame != nil, "The corner says so")

        let (code, _) = await read(QRView("https://example.com/arautils-check"))
        report(code == "https://example.com/arautils-check", "A QR code's content is copied, not its caption")

        let plain = NSView()
        plain.wantsLayer = true
        plain.layer?.backgroundColor = NSColor.systemTeal.cgColor
        let (nothing, _) = await read(plain, waitingFor: false)
        report(nothing == "before", "Nothing to read leaves the clipboard as it was")
    }

    private final class TextLinesView: NSView {
        let lines: [String]
        init(_ lines: [String]) {
            self.lines = lines
            super.init(frame: .zero)
        }
        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
        override var isFlipped: Bool { true }
        override func draw(_ dirtyRect: NSRect) {
            NSColor.white.setFill()
            bounds.fill()
            for (index, line) in lines.enumerated() {
                (line as NSString).draw(
                    at: NSPoint(x: 16, y: 8 + CGFloat(index) * 19.5),
                    withAttributes: [.font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.black]
                )
            }
        }
    }

    private final class QRView: NSView {
        let image: CGImage?
        init(_ text: String) {
            let filter = CIFilter(name: "CIQRCodeGenerator", parameters: ["inputMessage": Data(text.utf8)])
            image = filter?.outputImage.flatMap { CIContext().createCGImage($0, from: $0.extent) }
            super.init(frame: .zero)
        }
        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
        override func draw(_ dirtyRect: NSRect) {
            NSColor.white.setFill()
            bounds.fill()
            guard let image, let context = NSGraphicsContext.current?.cgContext else { return }
            context.interpolationQuality = .none
            context.draw(image, in: CGRect(x: bounds.midX - 120, y: bounds.midY - 100, width: 240, height: 240))
            ("Scan to open" as NSString).draw(at: NSPoint(x: bounds.midX - 40, y: 40), withAttributes: [.font: NSFont.systemFont(ofSize: 14)])
        }
    }

    /// Takes promised files and writes them into a folder.
    private final class DropPanel: NSPanel {
        init(_ frame: NSRect, into folder: URL) {
            super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            level = .floating
            isReleasedWhenClosed = false
            contentView = DropView(folder: folder)
        }
    }

    private final class DropView: NSView {
        let folder: URL
        let queue = OperationQueue()
        init(folder: URL) {
            self.folder = folder
            super.init(frame: .zero)
            wantsLayer = true
            layer?.backgroundColor = NSColor.systemTeal.cgColor
            registerForDraggedTypes(NSFilePromiseReceiver.readableDraggedTypes.map { NSPasteboard.PasteboardType($0) } + [.fileURL, .png])
        }
        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
        override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { .copy }
        override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
            let receivers = sender.draggingPasteboard.readObjects(forClasses: [NSFilePromiseReceiver.self]) as? [NSFilePromiseReceiver] ?? []
            for receiver in receivers {
                receiver.receivePromisedFiles(atDestination: folder, options: [:], operationQueue: queue) { @Sendable _, _ in }
            }
            return !receivers.isEmpty
        }
    }

    /// A small picture around the pointer, with the pointer in it, for a person to look at.
    private static func photographPointer() async {
        let location = NSEvent.mouseLocation, top = NSScreen.screens.first?.frame.height ?? 0
        let configuration = SCScreenshotConfiguration()
        configuration.showsCursor = true
        configuration.width = 96
        configuration.height = 96
        let rect = CGRect(x: location.x - 24, y: top - location.y - 24, width: 48, height: 48)
        guard let image = try? await SCScreenshotManager.captureScreenshot(rect: rect, configuration: configuration).sdrImage else {
            return print("  – No picture of the pointer")
        }
        let url = URL(fileURLWithPath: ".build/live-check/pointer.png", relativeTo: Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent())
        try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: url)
    }

    private static func isPlainColour(_ data: Data) -> Bool {
        let bytes = [UInt8](data)
        for index in stride(from: 4, to: bytes.count, by: 4) {
            for channel in 0..<3 where abs(Int(bytes[index + channel]) - Int(bytes[channel])) > 4 { return false }
        }
        return true
    }

    private static func patternWindow(on screen: NSScreen) -> NSPanel {
        let window = NSPanel(contentRect: NSRect(x: screen.frame.midX - 150, y: screen.frame.midY - 100, width: 300, height: 200),
                             styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.level = .popUpMenu
        window.contentView = PatternView(frame: NSRect(x: 0, y: 0, width: 300, height: 200))
        window.isReleasedWhenClosed = false
        window.orderFrontRegardless()
        return window
    }

    /// The test app's red window lies partly below its blue one.
    private static func checkCoveredWindow() async {
        guard let pid = NSRunningApplication.runningApplications(withBundleIdentifier: testApp).first?.processIdentifier else { return }
        tell("colors")
        await pause(0.4)
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        guard let entry = list.first(where: { $0[kCGWindowOwnerPID as String] as? Int32 == pid && $0[kCGWindowName as String] as? String == "Plain" }),
              let id = entry[kCGWindowNumber as String] as? UInt32, let bounds = entry[kCGWindowBounds as String] as? NSDictionary,
              let frame = CGRect(dictionaryRepresentation: bounds) else { return report(false, "Finds the red test window") }
        let known = await SystemScreen().windows()
        report(known?.contains { $0.id == id && $0.frame == frame && $0.level == 0 } == true, "The window is in the list with its frame")
        let start = ProcessInfo.processInfo.systemUptime
        guard let picture = await SystemScreen().picture(ofWindow: id) else { return report(false, "Captures a covered window") }
        let time = ProcessInfo.processInfo.systemUptime - start
        report(
            CGFloat(picture.image.width) == frame.width * picture.scale && CGFloat(picture.image.height) == frame.height * picture.scale,
            "A covered window is captured at its own size, without a shadow", time
        )
        let width = picture.image.width, data = pixels(of: picture.image) ?? Data()
        var red = 0, blue = 0
        for index in stride(from: 0, to: data.count, by: 4) {
            if data[index] > 200, data[index + 2] < 80 { red += 1 }
            if data[index + 2] > 200, data[index] < 80 { blue += 1 }
        }
        let share = Double(red) / Double(max(1, width * (picture.image.height - 64)))
        report(share > 0.9 && blue == 0, "It is whole: \(Int(share * 100))% of its content is its own red, \(blue) pixels are the other's blue")
        report(await SystemScreen().picture(ofWindow: 4_000_000_000) == nil, "A window that is gone gives no picture")
    }

    /// Whether a menu that is open in another app stays open, and is in the picture.
    private static func checkOpenMenu() async {
        guard let pid = NSRunningApplication.runningApplications(withBundleIdentifier: testApp).first?.processIdentifier else {
            return report(false, "The test app is running")
        }
        func menu() -> Bool {
            let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
            return list.contains {
                $0[kCGWindowOwnerPID as String] as? Int32 == pid && $0[kCGWindowLayer as String] as? Int == Int(CGWindowLevelForKey(.popUpMenuWindow))
            }
        }
        tell("openMenu")
        for _ in 0..<40 where !menu() { await pause(0.05) }
        guard menu() else { return print("  – The test app's menu did not open; not checked") }
        await pause(0.2)
        let overlay = CaptureOverlayController()
        overlay.cover(ScreenFreezer.displays())
        let frozen = try? await ScreenFreezer().freeze(ScreenFreezer.displays())
        report(frozen != nil && menu(), "An open menu of another app survives the clear panels")
        await pause(0.3)
        report(menu(), "It is still open a moment later")
        overlay.hide()
        tell("closeMenu")
        await pause(0.2)
    }
}

private final class PatternView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        for x in 0..<30 { for y in 0..<20 {
            NSColor(srgbRed: CGFloat(x) / 30, green: CGFloat(y) / 20, blue: (x + y) % 2 == 0 ? 1 : 0, alpha: 1).setFill()
            NSRect(x: x * 10, y: y * 10, width: 10, height: 10).fill()
        } }
    }
}
