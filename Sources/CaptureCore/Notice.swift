/// What the user is told after a capture. Folders are named as the user knows them.
public enum CaptureNotice: Equatable, Sendable {
    case copied
    case saved(folder: String)
    case copiedAndSaved(folder: String)
    case copiedInstead(folder: String)
    case copiedNotSaved(folder: String)
    case savedNotCopied(folder: String)
    case notCopied
    /// Neither the folder nor the clipboard took it.
    case lost
    case captureFailed
    /// The previous area was on a display that is gone, and fits on no other.
    case previousAreaGone
    /// Delete from the corner found no file to move to the Trash.
    case notDeleted
    case copiedText(lines: Int)
    /// What a code says.
    case copiedCode(String)
    case noText
    /// Vision failed or took too long.
    case notRead

    /// What became of a capture that was to go to `destination`.
    public static func result(_ destination: CaptureDestination, copied: Bool, saved: Bool, folder: String) -> CaptureNotice {
        switch destination {
        case .copy: copied ? .copied : .notCopied
        case .save: saved ? .saved(folder: folder) : copied ? .copiedInstead(folder: folder) : .lost
        case .copyAndSave:
            switch (copied, saved) {
            case (true, true): .copiedAndSaved(folder: folder)
            case (true, false): .copiedNotSaved(folder: folder)
            case (false, true): .savedNotCopied(folder: folder)
            case (false, false): .lost
            }
        }
    }

    public var isProblem: Bool {
        switch self {
        case .copied, .saved, .copiedAndSaved, .copiedText, .copiedCode: false
        default: true
        }
    }

    public var text: String {
        switch self {
        case .copied: "Copied"
        case .saved(let folder): "Saved to \(folder)"
        case .copiedAndSaved(let folder): "Copied and saved to \(folder)"
        case .copiedInstead(let folder): "Could not save to \(folder). Copied instead."
        case .copiedNotSaved(let folder): "Copied, but could not save to \(folder)."
        case .savedNotCopied(let folder): "Saved to \(folder), but could not copy."
        case .notCopied: "The capture could not be copied. Try again."
        case .lost: "The capture could be neither saved nor copied."
        case .captureFailed: "The screen could not be captured. Check Screen Recording under Permissions… in the menu."
        case .previousAreaGone: "The previous area was on a display that is not connected."
        case .notDeleted: "The file could not be moved to the Trash."
        case .copiedText(let lines): lines == 1 ? "Copied 1 line of text" : "Copied \(lines) lines of text"
        case .copiedCode(let content): "Copied: \(content)"
        case .noText: "No text found in this area."
        case .notRead: "The text could not be read."
        }
    }
}
