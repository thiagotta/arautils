import Foundation
import os

/// Unified logging for AraUtils. View with:
/// `log stream --level debug --predicate 'subsystem == "app.arautils"'`
public enum Log {
    public static let subsystem = "app.arautils"
    public static let app = Logger(subsystem: subsystem, category: "app")
    public static let switcher = Logger(subsystem: subsystem, category: "switcher")
    public static let capture = Logger(subsystem: subsystem, category: "capture")
    public static let windows = Logger(subsystem: subsystem, category: "windows")
    public static let layout = Logger(subsystem: subsystem, category: "layout")
    public static let input = Logger(subsystem: subsystem, category: "input")
    public static let perf = Logger(subsystem: subsystem, category: "perf")
    public static let signposter = OSSignposter(subsystem: subsystem, category: .pointsOfInterest)
}

/// Measures a hot-path interaction: an Instruments signpost interval plus a debug log line with the
/// elapsed milliseconds, so latency budgets can be checked without Instruments.
public struct PerfSpan: ~Copyable {
    private let name: StaticString
    private let state: OSSignpostIntervalState
    private let start: UInt64

    public init(_ name: StaticString) {
        self.name = name
        self.state = Log.signposter.beginInterval(name)
        self.start = DispatchTime.now().uptimeNanoseconds
    }

    public consuming func end() {
        Log.signposter.endInterval(name, state)
        let ms = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
        Log.perf.debug("\(String(describing: name), privacy: .public) \(ms, format: .fixed(precision: 2), privacy: .public) ms")
    }
}
