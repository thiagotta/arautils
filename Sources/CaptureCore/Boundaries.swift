import CoreGraphics
import Foundation

/// A picture and how it is meant to be seen.
public struct CapturedPicture: Sendable {
    public let image: CGImage
    /// Pixels per point.
    public let scale: CGFloat

    public init(image: CGImage, scale: CGFloat) {
        self.image = image
        self.scale = scale
    }
}

/// A capture ready to be pasted or saved.
public struct EncodedCapture: Sendable {
    public let png: Data
    /// Small, for the confirmation, with its size in points.
    public let preview: CapturedPicture
    /// The capture itself, at full size, for pinning and editing.
    public let picture: CapturedPicture

    public init(png: Data, preview: CapturedPicture, picture: CapturedPicture? = nil) {
        self.png = png
        self.preview = preview
        self.picture = picture ?? preview
    }
}

/// The screen as macOS shows it.
@MainActor
public protocol ScreenReading: AnyObject, Sendable {
    /// Answers at once, without asking anyone.
    var displays: [DisplaySnapshot] { get }
    var pointer: CGPoint { get }
    /// One picture per display, or an error when any of them is missing.
    func freeze(_ displays: [DisplaySnapshot]) async throws -> [FrozenDisplay]
    /// The windows on screen, front to back; nil when macOS does not say.
    func windows() async -> [ScreenWindow]?
    /// This window alone, as it is now; nil when it is gone or cannot be captured.
    func picture(ofWindow id: UInt32) async -> CapturedPicture?
    /// Puts the pointer there, as a key moved it.
    func movePointer(to point: CGPoint)
}

/// What covers the displays while the user chooses.
@MainActor
public protocol CaptureOverlayPresenting: AnyObject {
    /// What the coming session is for, before it covers the screen.
    func prepare(for kind: CaptureKind)
    func cover(_ displays: [DisplaySnapshot])
    func show(_ pictures: [FrozenDisplay])
    func setMode(_ mode: CaptureMachine.Mode)
    func highlight(_ highlight: CaptureHighlight?)
    /// Nil takes the magnifier away.
    func magnify(_ focus: MagnifierFocus?)
    func hide()
}

/// The line in the corner.
@MainActor
public protocol CaptureNoticePresenting: AnyObject {
    /// A thumbnail makes the picture something to act on and drag out.
    func show(_ notice: CaptureNotice, preview: CapturedPicture?, on display: DisplaySnapshot?, thumbnail: Thumbnail?)
    /// Returns whether one was showing, which may still be on the screen for a moment.
    func dismiss() -> Bool
}

/// What is needed to pin or edit a capture.
public struct PinRequest: Sendable {
    public let picture: CapturedPicture
    public let png: Data
    /// Where it was on screen, in global points from the top left; nil for a whole display.
    public let frame: CGRect?
    public let display: DisplaySnapshot

    public init(picture: CapturedPicture, png: Data, frame: CGRect?, display: DisplaySnapshot) {
        self.picture = picture
        self.png = png
        self.frame = frame
        self.display = display
    }
}

/// Keeps captures above other windows.
@MainActor
public protocol CapturePinning: AnyObject {
    func pin(_ request: PinRequest)
}

/// Opens captures for marking up.
@MainActor
public protocol CaptureEditing: AnyObject {
    func edit(_ request: PinRequest)
}

public protocol CaptureEncoding: Sendable {
    /// Cuts out these pixels, or takes all, and encodes them away from the main thread.
    func encode(_ picture: CapturedPicture, pixels: CGRect?) async -> EncodedCapture?
    /// Only the small picture for the corner, without encoding.
    func preview(_ picture: CapturedPicture, pixels: CGRect?) async -> CapturedPicture?
}

public extension CaptureEncoding {
    func preview(_ picture: CapturedPicture, pixels: CGRect?) async -> CapturedPicture? {
        await encode(picture, pixels: pixels)?.preview
    }
}

@MainActor
public protocol ClipboardWriting: AnyObject {
    /// The clipboard's change count after writing; nil when it did not take it.
    func write(png: Data) -> Int?
    /// Plain text; the change count, or nil when it did not take it.
    func write(text: String) -> Int?
    /// Empties it when nothing was copied since that change. Returns whether it did.
    func clear(ifUnchangedSince change: Int) -> Bool
}

public protocol CaptureReading: Sendable {
    /// Reads text and codes in these pixels, or in all of it, away from the main thread. Nil when
    /// reading failed.
    func read(_ picture: CapturedPicture, pixels: CGRect?) async -> ReadText?
}

public protocol CaptureStoring: Sendable {
    /// Writes a new file, never over another one. Nil is the default folder, which is created.
    /// Returns the file's path; nil when it could not be written.
    func save(_ png: Data, at date: Date, in folder: String?) async -> String?
    /// What the user calls the folder.
    func name(of folder: String?) -> String
    /// Moves it to the Trash. Returns whether it did.
    func trash(_ path: String) async -> Bool
    /// Shows it selected in Finder, or its folder when it is gone.
    @MainActor func reveal(_ path: String)
}

public extension CaptureOverlayPresenting {
    func prepare(for kind: CaptureKind) {}
}
