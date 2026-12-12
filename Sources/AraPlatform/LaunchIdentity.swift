import Darwin
import Foundation

/// Whom macOS holds responsible for this process. Permission prompts and grants go to the
/// responsible app, which for a program started from a shell is the app that owns the shell.
public enum LaunchIdentity {
    /// Marks a process started by `relaunch()`, so that it can never relaunch itself again.
    public static let relaunchedFlag = "--relaunched"

    /// Asks a newly started copy to show the setup window even when nothing is missing.
    public static let showSetupFlag = "--show-setup"

    /// True when this process answers for itself, or when macOS does not say.
    public static var isOwn: Bool {
        guard let responsiblePID = PrivateSymbols.responsiblePID else { return true }
        let pid = getpid()
        let responsible = responsiblePID(pid)
        return responsible <= 0 || responsible == pid
    }

    /// Starts this bundle again once the current process has gone. Call it right before quitting.
    public static func reopenAfterExit() {
        let shell = Process()
        shell.executableURL = URL(fileURLWithPath: "/bin/sh")
        shell.arguments = [
            "-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 0.1; done; exec /usr/bin/open \"$2\" --args \"$3\"",
            "sh", String(getpid()), Bundle.main.bundlePath, showSetupFlag,
        ]
        try? shell.run()
    }

    /// Starts this bundle through Launch Services. Returns the exit code for the current process.
    public static func relaunch() -> Int32 {
        let open = Process()
        open.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        open.arguments = [Bundle.main.bundlePath, "--args", relaunchedFlag]
        do {
            try open.run()
            open.waitUntilExit()
            return open.terminationStatus
        } catch {
            FileHandle.standardError.write(Data("Could not start AraUtils: \(error.localizedDescription)\n".utf8))
            return 1
        }
    }
}
