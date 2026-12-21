import CoreGraphics

/// What AraUtils knows about the windows it arranged: where each was before, and where it put it
/// last. Windows are keyed by their WindowServer number.
public struct LayoutMemory: Sendable {
    /// A request handed to the window, to be confirmed by `didArrange` or `didFail`.
    public struct Request: Hashable, Sendable {
        public let window: UInt32
        fileprivate let number: Int
    }

    private struct Arrangement {
        var placement: Placement
        var screen: UInt32
        /// The frame asked for.
        var intended: CGRect
        /// What the window answered; nil while the request is under way.
        var received: CGRect?
        var request: Int
    }

    private struct Entry {
        var before: RememberedFrame?
        var last: Arrangement?
    }

    private var entries: [UInt32: Entry] = [:]
    private var requests = 0

    public init() {}

    /// How a press finds the window whose frame is `frame` now, or nil without screens.
    public func situation(of window: UInt32, frame: CGRect, screens: [LayoutScreen]) -> LayoutSituation? {
        let entry = entries[window]
        // While a request is under way, the next press goes on from where it is going.
        if let last = entry?.last, last.received == nil, let screen = screens.first(where: { $0.id == last.screen }) {
            return LayoutSituation(frame: last.intended, placement: last.placement, screen: screen, before: entry?.before)
        }
        guard let screen = LayoutGeometry.screen(of: frame, among: screens) else { return nil }
        if let last = entry?.last, let received = last.received, LayoutGeometry.matches(received, frame),
           let then = screens.first(where: { $0.id == last.screen }) {
            return LayoutSituation(frame: frame, placement: last.placement, screen: then, before: entry?.before)
        }
        let placement = Placement.arranged.first { placement in
            placement.frame(in: screen.usable).map { LayoutGeometry.matches($0, frame) } ?? false
        } ?? .free
        return LayoutSituation(frame: frame, placement: placement, screen: screen, before: entry?.before)
    }

    /// Records that `outcome` is being asked of a window found in `situation`.
    public mutating func willArrange(_ window: UInt32, from situation: LayoutSituation, to outcome: LayoutOutcome) -> Request? {
        guard case .arrange(let frame, let placement, let screen) = outcome else { return nil }
        requests += 1
        var entry = entries[window] ?? Entry()
        if situation.placement == .free, placement != .free {
            // The first arrangement since the window was last free: remember where it was.
            entry.before = RememberedFrame(frame: situation.frame, screen: situation.screen.id)
        }
        entry.last = Arrangement(placement: placement, screen: screen.id, intended: frame, received: nil, request: requests)
        entries[window] = entry
        return Request(window: window, number: requests)
    }

    /// The window answered with `frame`. Only the latest request counts.
    public mutating func didArrange(_ request: Request, frame: CGRect) {
        guard var last = entries[request.window]?.last, last.request == request.number else { return }
        last.received = frame
        entries[request.window]?.last = last
    }

    /// The window did not move; from now on its frame says where it is.
    public mutating func didFail(_ request: Request) {
        guard entries[request.window]?.last?.request == request.number else { return }
        entries[request.window]?.last = nil
    }

    /// Whether a request for this window is still under way.
    public func isBusy(_ window: UInt32) -> Bool {
        entries[window]?.last.map { $0.received == nil } ?? false
    }

    /// The window has closed.
    public mutating func forget(_ window: UInt32) {
        entries[window] = nil
    }

    /// Keeps only these windows.
    public mutating func keep(_ windows: Set<UInt32>) {
        entries = entries.filter { windows.contains($0.key) }
    }
}
