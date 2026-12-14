import AppKit
import AraCore
import SwitcherCore
import UniformTypeIdentifiers

/// Opens files that were dropped on a tile, and knows beforehand which apps can.
@MainActor
public final class FileOpener: FileOpening {
    public init() {}

    /// Finds, in the background, the running apps that declare to open all of these files.
    ///
    /// Goes by the names alone. Looking into a file on the desktop or in the downloads could make
    /// macOS ask for access, although the user may only be passing by.
    public func apps(for files: [URL], _ deliver: @escaping @MainActor (Set<Int32>) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let found = Self.apps(for: files)
            DispatchQueue.main.async { deliver(found) }
        }
    }

    private nonisolated static func apps(for files: [URL]) -> Set<Int32> {
        guard let types = types(of: files) else { return [] }
        var common: Set<String>?
        for type in types {
            let able = Set(NSWorkspace.shared.urlsForApplications(toOpen: type).compactMap { Bundle(url: $0)?.bundleIdentifier })
            common = common?.intersection(able) ?? able
            if common?.isEmpty == true { return [] }
        }
        guard let common else { return [] }
        return Set(NSWorkspace.shared.runningApplications.filter { $0.bundleIdentifier.map(common.contains) ?? false }.map(\.processIdentifier))
    }

    /// The kinds of these files, or nil when the name of one does not tell.
    nonisolated static func types(of files: [URL]) -> Set<UTType>? {
        var types: Set<UTType> = []
        for file in files {
            let type = file.pathExtension.isEmpty
                ? (file.hasDirectoryPath ? .folder : nil)
                : UTType(filenameExtension: file.pathExtension, conformingTo: file.hasDirectoryPath ? .directory : .data)
            // Nobody has declared made-up ones, which is what unknown extensions become.
            guard let type, !type.isDynamic else {
                guard file.hasDirectoryPath else { return nil }
                types.insert(.folder)
                continue
            }
            types.insert(type)
        }
        return types
    }

    public func open(_ files: [URL], in app: Int32) {
        guard let url = NSRunningApplication(processIdentifier: app)?.bundleURL else { return NSSound.beep() }
        NSWorkspace.shared.open(files, withApplicationAt: url, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            guard let error else { return }
            Log.switcher.error("Opening dropped files failed: \((error as NSError).code)")
            DispatchQueue.main.async { NSSound.beep() }
        }
    }
}
