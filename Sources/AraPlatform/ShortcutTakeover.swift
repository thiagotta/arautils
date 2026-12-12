import AraCore
import Foundation

/// Switches shortcuts of macOS off while AraUtils uses them, and gives them back.
///
/// macOS keeps them off even after the app that did it has ended. Three things make sure they come
/// back: `release()`, the guard process, and `recover()` at the next launch.
@MainActor
public final class ShortcutTakeover {
    /// What this needs from macOS.
    public struct System {
        public var replaceable: @MainActor () -> [KeyCombo: [Int32]] = { SystemShortcuts.replaceable }
        public var isEnabled: @MainActor (Int32) -> Bool = { SystemShortcuts.isEnabled(id: $0) }
        public var setEnabled: @MainActor (Bool, Int32) -> Void = { SystemShortcuts.setEnabled($0, id: $1) }
        /// Tells the guard what to give back. Returns false when there is no working guard.
        public var tellGuard: @MainActor ([Int32]) -> Bool
        /// The mark that outlives this process.
        public var remembered: @MainActor () -> [Int32]
        public var remember: @MainActor ([Int32]) -> Void

        public init(
            tellGuard: @escaping @MainActor ([Int32]) -> Bool, remembered: @escaping @MainActor () -> [Int32],
            remember: @escaping @MainActor ([Int32]) -> Void
        ) {
            self.tellGuard = tellGuard
            self.remembered = remembered
            self.remember = remember
        }
    }

    private let system: System
    /// The numbers of the shortcuts switched off right now.
    public private(set) var taken: [Int32] = []
    /// Whether the mark is this instance's. Another copy of AraUtils may have left one, too.
    private var ownsMark = false

    public init(system: System) {
        self.system = system
    }

    /// Gives back what an earlier run left switched off. Call it once, at launch.
    public func recover() {
        let left = system.remembered()
        guard !left.isEmpty else { return }
        Log.input.notice("Giving macOS back shortcuts \(left, privacy: .public), left from an earlier run")
        left.forEach { system.setEnabled(true, $0) }
        system.remember([])
    }

    private func mark(_ ids: [Int32]) {
        system.remember(ids)
        ownsMark = !ids.isEmpty
    }

    /// Takes over the shortcuts of macOS among these, and gives back all others. Ones already taken
    /// that something else switched on again are switched off again.
    /// Returns false, with nothing taken, when that is not possible safely.
    public func take(_ combos: Set<KeyCombo>) -> Bool {
        let wanted = system.replaceable().filter { combos.contains($0.key) }.values.flatMap { $0 }.sorted()
        // One that is off already is off for a reason of its own, and stays so afterwards.
        let new = wanted.filter { !taken.contains($0) && system.isEnabled($0) }
        let old = taken.filter { !wanted.contains($0) }
        let lapsed = taken.filter { wanted.contains($0) && system.isEnabled($0) }
        if !lapsed.isEmpty {
            Log.input.notice("Shortcuts \(lapsed, privacy: .public) of macOS were on again")
            lapsed.forEach { system.setEnabled(false, $0) }
            guard lapsed.allSatisfy({ !system.isEnabled($0) }) else {
                release()
                return false
            }
        }
        guard !new.isEmpty || !old.isEmpty else { return true }

        if !new.isEmpty {
            let all = taken + new
            mark(all)
            guard system.tellGuard(all) else {
                Log.input.error("No guard, so no shortcuts of macOS are taken over")
                release()
                return false
            }
            taken = all
            new.forEach { system.setEnabled(false, $0) }
            guard new.allSatisfy({ !system.isEnabled($0) }) else {
                Log.input.error("macOS kept shortcuts \(new, privacy: .public)")
                release()
                return false
            }
        }
        if !old.isEmpty {
            old.forEach { system.setEnabled(true, $0) }
            taken.removeAll(where: old.contains)
            _ = system.tellGuard(taken)
            mark(taken)
        }
        Log.input.info("Shortcuts of macOS taken over: \(self.taken, privacy: .public)")
        return true
    }

    /// Gives everything back.
    public func release() {
        if !taken.isEmpty {
            taken.forEach { system.setEnabled(true, $0) }
            taken = []
            _ = system.tellGuard([])
            Log.input.info("Shortcuts of macOS given back")
        }
        if ownsMark { mark([]) }
    }

    /// The guard ended. Returns false when there is no other and everything was given back.
    public func guardEnded() -> Bool {
        guard !taken.isEmpty else { return true }
        // A guard that ends on its own has already switched them on again.
        if system.tellGuard(taken) {
            taken.forEach { system.setEnabled(false, $0) }
            return true
        }
        release()
        return false
    }
}

/// Runs `arautils-guard`, which gives shortcuts back if this process ends without doing so.
@MainActor
public final class GuardProcess {
    /// Called when the guard ended although it should not have.
    public var onEnd: (@MainActor () -> Void)?

    private let executable: URL
    private var process: Process?
    private var pipe: Pipe?
    private var startedAt: TimeInterval = -.infinity

    public init(executable: URL) {
        self.executable = executable
    }

    public static var bundled: URL { Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/arautils-guard") }
    public var isAvailable: Bool { FileManager.default.isExecutableFile(atPath: executable.path) }

    public var processIdentifier: pid_t? { process?.processIdentifier }

    /// Returns false when the guard cannot be started or does not listen.
    public func tell(_ taken: [Int32]) -> Bool {
        if process?.isRunning != true {
            // Without anything to give back there is nothing to guard.
            guard !taken.isEmpty else { return true }
            guard start() else { return false }
        }
        guard let pipe else { return false }
        let line = Array(GuardProtocol.line(taken).utf8)
        return write(pipe.fileHandleForWriting.fileDescriptor, line, line.count) == line.count
    }

    private func start() -> Bool {
        // One that ends again right away is broken; do not start it over and over.
        let now = ProcessInfo.processInfo.systemUptime
        guard isAvailable, now - startedAt > 10 else { return false }
        startedAt = now
        let pipe = Pipe()
        // Writing to a guard that is gone must be an error, not the end of AraUtils.
        _ = fcntl(pipe.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        _ = fcntl(pipe.fileHandleForWriting.fileDescriptor, F_SETFD, FD_CLOEXEC)
        let process = Process()
        process.executableURL = executable
        process.standardInput = pipe
        process.terminationHandler = { [weak self] ended in
            let id = ended.processIdentifier
            DispatchQueue.main.async { self?.ended(id) }
        }
        do { try process.run() } catch {
            Log.input.error("Guard: \(error.localizedDescription, privacy: .public)")
            return false
        }
        self.process = process
        self.pipe = pipe
        return true
    }

    private func ended(_ id: pid_t) {
        guard process?.processIdentifier == id else { return }
        process = nil
        pipe = nil
        Log.input.error("The guard ended")
        onEnd?()
    }
}
