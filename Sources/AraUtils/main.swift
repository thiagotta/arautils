import AppKit
import AraPlatform

let arguments = CommandLine.arguments

if let flag = arguments.firstIndex(of: "--snapshots"), arguments.indices.contains(flag + 1) {
    exit(SnapshotRunner.run(outputDirectory: arguments[flag + 1]))
}
if arguments.contains(Permissions.screenRecordingStatusFlag) {
    exit(Permissions.screenRecordingStatusExitCode())
}
if arguments.contains(LiveCheck.flag) {
    LiveCheck.run()
}
if arguments.contains("--diagnose") {
    exit(Diagnostics.run())
}

// Run outside its bundle (`swift run`), the app has a different identity: macOS would ask for
// permissions on behalf of the terminal, or of this one binary, instead of AraUtils.
guard Bundle.main.bundleIdentifier == "app.arautils.AraUtils" else {
    FileHandle.standardError.write(Data("Start AraUtils with scripts/run.sh [debug] so it keeps its permissions.\n".utf8))
    exit(2)
}

// Started straight from a shell, the app counts as part of whatever owns that shell, and macOS
// would ask for permissions in that app's name. Hand over to Launch Services, which starts it (or
// brings forward the copy already running) as itself.
if !LaunchIdentity.isOwn, !arguments.contains(LaunchIdentity.relaunchedFlag) {
    exit(LaunchIdentity.relaunch())
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.setActivationPolicy(.accessory)
application.run()
