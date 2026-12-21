import AraCore
import CaptureCore
import CoreGraphics
import Foundation
import Vision

/// Reads text and codes with Vision, on the Mac.
public struct VisionReader: CaptureReading {
    public init() {}

    public func read(_ picture: CapturedPicture, pixels: CGRect?) async -> ReadText? {
        let image = pixels.flatMap { picture.image.cropping(to: $0) } ?? (pixels == nil ? picture.image : nil)
        guard let image else { return nil }
        var text = RecognizeTextRequest()
        text.recognitionLevel = .accurate
        text.automaticallyDetectsLanguage = true
        text.usesLanguageCorrection = true
        let codes = DetectBarcodesRequest()
        do {
            async let lines = text.perform(on: image)
            async let found = codes.perform(on: image)
            let read = try await lines.compactMap { observation in
                observation.topCandidates(1).first.map { Line(text: $0.string, box: observation.boundingBox.cgRect) }
            }
            let payloads = try await found.compactMap { code in
                code.payloadString.map { Line(text: $0, box: code.boundingBox.cgRect) }
            }
            return ReadText(lines: Line.inReadingOrder(read), codes: Line.inReadingOrder(payloads))
        } catch {
            Log.capture.error("Could not read text: \(String(describing: error), privacy: .public)")
            return nil
        }
    }
}

/// A piece of text and where it is, in Vision's coordinates: 0 to 1, from the lower left.
struct Line: Equatable {
    let text: String
    let box: CGRect

    /// Top to bottom; side by side, left to right, when their middles are within half a line.
    static func inReadingOrder(_ lines: [Line]) -> [String] {
        lines.sorted { a, b in
            let sameRow = abs(a.box.midY - b.box.midY) < min(a.box.height, b.box.height) / 2
            return sameRow ? a.box.minX < b.box.minX : a.box.midY > b.box.midY
        }.map(\.text)
    }
}
