import AppKit

let arguments = CommandLine.arguments

if let flag = arguments.firstIndex(of: "--snapshots"), arguments.indices.contains(flag + 1) {
    exit(SnapshotRunner.run(outputDirectory: arguments[flag + 1]))
}
if arguments.contains("--diagnose") {
    exit(Diagnostics.run())
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.setActivationPolicy(.accessory)
application.run()
