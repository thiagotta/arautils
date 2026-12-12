import AppKit

let arguments = CommandLine.arguments

if let flag = arguments.firstIndex(of: "--snapshots"), arguments.indices.contains(flag + 1) {
    exit(SnapshotRunner.run(outputDirectory: arguments[flag + 1]))
}
if arguments.contains("--diagnose") {
    exit(Diagnostics.run())
}

// Run outside its bundle (`swift run`), the app has a different identity: macOS would ask for
// permissions on behalf of the terminal, or of this one binary, instead of arautils.
guard Bundle.main.bundleIdentifier == "app.arautils.AraUtils" else {
    FileHandle.standardError.write(Data("Start arautils with scripts/run.sh [debug] so it keeps its permissions.\n".utf8))
    exit(2)
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.setActivationPolicy(.accessory)
application.run()
