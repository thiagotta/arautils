import AraCore
import CoreGraphics
import Foundation
@preconcurrency import ScreenCaptureKit
import SwitcherCore

/// Window thumbnails from ScreenCaptureKit.
///
/// Captures run off the main thread, at most two at a time, and only when the switcher asks for
/// them, which is only while its panel is on screen. The main actor holds one image per window.
@MainActor
public final class ThumbnailService: ThumbnailProviding {
    public let isEnabled: Bool

    private var cache: [WindowID: CGImage] = [:]
    private var generation = 0
    private var task: Task<Void, Never>?
    private let worker = CaptureWorker()

    /// - Parameter isEnabled: whether screen recording is allowed. Defaults to what macOS reports,
    ///   without ever causing the system prompt.
    public init(isEnabled: Bool = CGPreflightScreenCaptureAccess()) {
        self.isEnabled = isEnabled
    }

    public func cached(for window: WindowID) -> CGImage? { cache[window] }

    public func refresh(
        _ windows: [WindowSnapshot], maxPixelHeight: Int,
        deliver: @escaping @MainActor (WindowID, CGImage) -> Void
    ) {
        cancelRefresh()
        guard isEnabled, !windows.isEmpty else { return }
        let generation = generation
        let ids = windows.map(\.id)
        let worker = worker
        let started = ProcessInfo.processInfo.systemUptime

        task = Task.detached(priority: .userInitiated) { [weak self] in
            await worker.reloadWindowsIfStale()
            await withTaskGroup(of: (WindowID, CGImage?).self) { group in
                var pending = ids.makeIterator()
                func startNext() {
                    guard !Task.isCancelled, let id = pending.next() else { return }
                    group.addTask { (id, await worker.capture(id.raw, maxPixelHeight: maxPixelHeight)) }
                }
                for _ in 0..<CaptureWorker.maxConcurrent { startNext() }
                for await (id, image) in group {
                    if let image {
                        await self?.store(image, for: id, generation: generation, deliver: deliver)
                    }
                    startNext()
                }
            }
            let elapsed = (ProcessInfo.processInfo.systemUptime - started) * 1000
            Log.perf.debug("thumbnails: \(ids.count) windows in \(elapsed, format: .fixed(precision: 0)) ms")
        }
    }

    public func cancelRefresh() {
        generation += 1
        task?.cancel()
        task = nil
    }

    public func prune(keeping alive: Set<WindowID>) {
        guard cache.keys.contains(where: { !alive.contains($0) }) else { return }
        cache = cache.filter { alive.contains($0.key) }
    }

    private func store(
        _ image: CGImage, for id: WindowID, generation: Int,
        deliver: @MainActor (WindowID, CGImage) -> Void
    ) {
        cache[id] = image
        // A capture that was already under way when its refresh was cancelled is still worth
        // keeping for next time, but nobody is waiting for it.
        if generation == self.generation { deliver(id, image) }
    }
}

/// Owns everything ScreenCaptureKit hands out, none of which may cross threads freely.
private actor CaptureWorker {
    static let maxConcurrent = 2
    private static let reloadInterval: TimeInterval = 1

    private var windows: [CGWindowID: SCWindow] = [:]
    private var loadedAt: TimeInterval = -.infinity
    private var loading: Task<Void, Never>?

    /// Refreshes the list of capturable windows, at most once a second.
    func reloadWindowsIfStale() async {
        if let loading {
            await loading.value
            return
        }
        guard ProcessInfo.processInfo.systemUptime - loadedAt >= Self.reloadInterval else { return }
        let task = Task { await self.reloadWindows() }
        loading = task
        await task.value
        loading = nil
    }

    private func reloadWindows() async {
        loadedAt = ProcessInfo.processInfo.systemUptime
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
            windows = Dictionary(content.windows.map { ($0.windowID, $0) }, uniquingKeysWith: { first, _ in first })
        } catch {
            // No answer is not "no windows": keep the list we had.
            Log.windows.error("Could not list capturable windows: \(error.localizedDescription, privacy: .public)")
        }
    }

    func capture(_ id: CGWindowID, maxPixelHeight: Int) async -> CGImage? {
        if windows[id] == nil { await reloadWindowsIfStale() }
        guard let window = windows[id], !Task.isCancelled else { return nil }

        let filter = SCContentFilter(desktopIndependentWindow: window)
        let size = filter.contentRect.size
        let scale = CGFloat(filter.pointPixelScale)
        guard size.width >= 1, size.height >= 1, scale > 0 else { return nil }
        let shrink = min(1, CGFloat(maxPixelHeight) / (size.height * scale))

        let configuration = SCStreamConfiguration()
        configuration.width = max(1, Int((size.width * scale * shrink).rounded()))
        configuration.height = max(1, Int((size.height * scale * shrink).rounded()))
        configuration.showsCursor = false
        configuration.ignoreShadowsSingleWindow = true
        configuration.scalesToFit = true

        do {
            return try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
        } catch {
            // Usually the window closed between listing and capturing; drop it so the next
            // request looks it up again.
            windows[id] = nil
            return nil
        }
    }
}
