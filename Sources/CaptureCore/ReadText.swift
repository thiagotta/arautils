import Foundation

/// What was read in a chosen part of the screen.
public struct ReadText: Equatable, Sendable {
    /// In reading order.
    public var lines: [String]
    /// What codes with text in them say, in reading order.
    public var codes: [String]

    public init(lines: [String] = [], codes: [String] = []) {
        self.lines = lines
        self.codes = codes
    }

    /// Codes win over the text around them. Nil when there is nothing.
    public var clipboardText: String? {
        let chosen = codes.isEmpty ? lines : codes
        let text = chosen.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        return text.isEmpty ? nil : text.joined(separator: "\n")
    }

    /// What the corner says once it is on the clipboard, or that there was nothing.
    public var notice: CaptureNotice {
        guard let text = clipboardText else { return .noText }
        if !codes.isEmpty { return .copiedCode(text.replacingOccurrences(of: "\n", with: " ")) }
        return .copiedText(lines: text.split(separator: "\n", omittingEmptySubsequences: false).count)
    }
}
