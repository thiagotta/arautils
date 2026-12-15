import CoreGraphics
import Foundation

/// The size beside a selection. Coordinates count from the top left of the display.
enum SizeLabel {
    static let height: CGFloat = 20
    static let gap: CGFloat = 8

    /// In points, as macOS shows it.
    static func text(for size: CGSize) -> String { "\(Int(size.width.rounded())) × \(Int(size.height.rounded()))" }

    /// Below the lower right corner, above the selection when there is no room, or inside it.
    static func frame(for selection: CGRect, width: CGFloat, in bounds: CGRect) -> CGRect {
        let rightmost = bounds.maxX - width - gap
        let x = min(max(selection.maxX - width, bounds.minX + gap), rightmost)
        let y: CGFloat = if selection.maxY + gap + height + gap <= bounds.maxY {
            selection.maxY + gap
        } else if selection.minY - gap - height - gap >= bounds.minY {
            selection.minY - gap - height
        } else {
            min(selection.maxY, bounds.maxY) - gap - height
        }
        // Inside, it keeps off the edge as well.
        let isInside = y >= selection.minY && y < selection.maxY
        return CGRect(x: isInside ? min(x, max(bounds.minX + gap, selection.maxX - width - gap)) : x, y: y, width: width, height: height)
    }
}
