import Foundation

/// What can be done with a capture from its picture in the corner.
public enum ThumbnailAction: String, CaseIterable, Sendable {
    case copy, save, showInFinder, pin, delete, close

    /// In the order the buttons stand. Copy only when the capture is not on the clipboard, Save
    /// only when it has no file.
    public static func available(copied: Bool, saved: Bool) -> [ThumbnailAction] {
        (copied ? [] : [.copy]) + (saved ? [.showInFinder] : [.save]) + [.pin, .delete, .close]
    }

    public var title: String {
        switch self {
        case .copy: "Copy"
        case .save: "Save"
        case .showInFinder: "Show in Finder"
        case .pin: "Pin"
        case .delete: "Delete"
        case .close: "Close"
        }
    }
}

/// The capture behind the picture in the corner, for acting on it and dragging it out.
public struct Thumbnail: Sendable {
    public let actions: [ThumbnailAction]
    public let png: Data
    /// What a file of it is called when dropped.
    public let fileName: String
    /// Its file, once it has one.
    public let path: String?

    public init(actions: [ThumbnailAction], png: Data, fileName: String, path: String?) {
        self.actions = actions
        self.png = png
        self.fileName = fileName
        self.path = path
    }
}
