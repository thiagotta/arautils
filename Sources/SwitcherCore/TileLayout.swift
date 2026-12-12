import CoreGraphics

/// Sizes that drive the switcher grid. Defaults mirror docs/design/design-system.md.
public struct TileMetrics: Equatable, Sendable {
    /// Thumbnail slot heights to try, largest first.
    public var slotHeights: [CGFloat] = [112, 88, 72]
    /// Slot width as a multiple of slot height is clamped to this range.
    /// The lower end leaves room for a title beside the icon.
    public var aspectRange: ClosedRange<CGFloat> = 1.2...2.2
    /// Used when a window's aspect ratio is unknown.
    public var defaultAspect: CGFloat = 1.5
    public var tilePadding: CGFloat = 8
    public var labelGap: CGFloat = 8
    public var labelHeight: CGFloat = 20
    public var tileGap: CGFloat = 8
    public var panelPadding: CGFloat = 16
    public var maxWidthFraction: CGFloat = 0.9
    public var maxHeightFraction: CGFloat = 0.8
    public var emptyPanelSize = CGSize(width: 280, height: 96)
    public var searchFieldHeight: CGFloat = 36
    /// While searching, the panel is at least this wide.
    public var searchMinimumWidth: CGFloat = 640
    public var sectionHeight: CGFloat = 28
    public var tabRowHeight: CGFloat = 44
    /// For a line that says there is nothing.
    public var messageHeight: CGFloat = 64
    public var noteHeight: CGFloat = 24

    public init() {}

    public func tileHeight(slotHeight: CGFloat) -> CGFloat {
        tilePadding + slotHeight + labelGap + labelHeight + tilePadding
    }

    public func tileWidth(aspect: CGFloat?, slotHeight: CGFloat) -> CGFloat {
        let clamped = min(max(aspect ?? defaultAspect, aspectRange.lowerBound), aspectRange.upperBound)
        return (clamped * slotHeight).rounded() + 2 * tilePadding
    }
}

public struct TileLayoutResult: Equatable, Sendable {
    /// Outer size of the panel, including its padding.
    public var panelSize: CGSize
    /// Size of the scrollable content (all rows), excluding panel padding.
    public var contentSize: CGSize
    /// Tile frames in content coordinates, origin top-left, y growing downwards.
    public var frames: [CGRect]
    public var slotHeight: CGFloat
    /// Whether the content is taller than the panel and must scroll.
    public var scrolls: Bool
    public var rowCount: Int
}

/// Arranges tiles in centred rows, picking the largest tile size that fits the screen.
public enum TileLayout {
    /// - Parameters:
    ///   - aspectRatios: one entry per window, nil when unknown.
    ///   - visibleSize: the usable area of the screen the panel appears on.
    public static func compute(
        aspectRatios: [CGFloat?], visibleSize: CGSize, metrics: TileMetrics = TileMetrics()
    ) -> TileLayoutResult {
        guard !aspectRatios.isEmpty, let smallest = metrics.slotHeights.last else {
            return TileLayoutResult(
                panelSize: metrics.emptyPanelSize, contentSize: .zero, frames: [], slotHeight: 0,
                scrolls: false, rowCount: 0
            )
        }
        let maxContentWidth = max(1, (visibleSize.width * metrics.maxWidthFraction).rounded(.down) - 2 * metrics.panelPadding)
        let maxContentHeight = max(1, (visibleSize.height * metrics.maxHeightFraction).rounded(.down) - 2 * metrics.panelPadding)

        var chosen: (slot: CGFloat, rows: [[CGFloat]])?
        for slot in metrics.slotHeights {
            let widths = aspectRatios.map { metrics.tileWidth(aspect: $0, slotHeight: slot) }
            let rows = balancedRows(widths, maxWidth: maxContentWidth, gap: metrics.tileGap)
            chosen = (slot, rows)
            if contentHeight(rows: rows.count, slot: slot, metrics: metrics) <= maxContentHeight { break }
        }
        let (slot, rows) = chosen ?? (smallest, [])

        let tileHeight = metrics.tileHeight(slotHeight: slot)
        let rowWidths = rows.map { rowWidth($0, gap: metrics.tileGap) }
        let contentWidth = rowWidths.max() ?? 0
        let fullHeight = contentHeight(rows: rows.count, slot: slot, metrics: metrics)

        var frames: [CGRect] = []
        frames.reserveCapacity(aspectRatios.count)
        for (rowIndex, row) in rows.enumerated() {
            var x = ((contentWidth - rowWidths[rowIndex]) / 2).rounded()
            let y = CGFloat(rowIndex) * (tileHeight + metrics.tileGap)
            for width in row {
                frames.append(CGRect(x: x, y: y, width: width, height: tileHeight))
                x += width + metrics.tileGap
            }
        }

        let visibleHeight = min(fullHeight, maxContentHeight)
        return TileLayoutResult(
            panelSize: CGSize(width: contentWidth + 2 * metrics.panelPadding, height: visibleHeight + 2 * metrics.panelPadding),
            contentSize: CGSize(width: contentWidth, height: fullHeight),
            frames: frames, slotHeight: slot, scrolls: fullHeight > maxContentHeight, rowCount: rows.count
        )
    }

    /// The index reached by moving one row up or down from `index`, choosing the tile whose
    /// centre is horizontally closest; nil when there is no row in that direction.
    public static func index(from index: Int, movingRows delta: Int, in frames: [CGRect]) -> Int? {
        guard frames.indices.contains(index), delta != 0 else { return nil }
        let rowYs = Array(Set(frames.map(\.minY))).sorted()
        guard let row = rowYs.firstIndex(of: frames[index].minY) else { return nil }
        let targetRow = row + delta
        guard rowYs.indices.contains(targetRow) else { return nil }
        let centre = frames[index].midX
        return frames.indices
            .filter { frames[$0].minY == rowYs[targetRow] }
            .min { abs(frames[$0].midX - centre) < abs(frames[$1].midX - centre) }
    }

    private static func contentHeight(rows: Int, slot: CGFloat, metrics: TileMetrics) -> CGFloat {
        guard rows > 0 else { return 0 }
        return CGFloat(rows) * metrics.tileHeight(slotHeight: slot) + CGFloat(rows - 1) * metrics.tileGap
    }

    private static func rowWidth(_ row: [CGFloat], gap: CGFloat) -> CGFloat {
        row.reduce(0, +) + CGFloat(max(0, row.count - 1)) * gap
    }

    private static func greedyRows(_ widths: [CGFloat], maxWidth: CGFloat, gap: CGFloat) -> [[CGFloat]] {
        var rows: [[CGFloat]] = []
        var current: [CGFloat] = []
        var used: CGFloat = 0
        for width in widths {
            let needed = current.isEmpty ? width : used + gap + width
            if !current.isEmpty, needed > maxWidth {
                rows.append(current)
                current = [width]
                used = width
            } else {
                current.append(width)
                used = needed
            }
        }
        if !current.isEmpty { rows.append(current) }
        return rows
    }

    /// Greedy wrapping leaves a ragged last row (six tiles then one). This keeps the same number
    /// of rows but narrows the wrap width until the rows are as even as they can be.
    private static func balancedRows(_ widths: [CGFloat], maxWidth: CGFloat, gap: CGFloat) -> [[CGFloat]] {
        let greedy = greedyRows(widths, maxWidth: maxWidth, gap: gap)
        guard greedy.count > 1 else { return greedy }
        let total = rowWidth(widths, gap: gap)
        var limit = max(widths.max() ?? 0, (total / CGFloat(greedy.count)).rounded(.up))
        while limit < maxWidth {
            let rows = greedyRows(widths, maxWidth: limit, gap: gap)
            if rows.count == greedy.count { return rows }
            limit += 8
        }
        return greedy
    }
}

public struct SearchLayoutResult: Equatable, Sendable {
    /// Windows, then tabs, in content coordinates as in `TileLayoutResult`.
    public var frames: [CGRect]
    public var contentHeight: CGFloat
    /// Where the heading of the tabs goes, if there are any.
    public var sectionY: CGFloat?
}

/// Arranges search results in a panel that keeps its width and tile size while the user types.
public enum SearchLayout {
    /// - Parameters:
    ///   - aspectRatios: one entry per window found, nil when unknown.
    ///   - isFiltered: without anything to look for, the windows are arranged as they were before.
    ///   - width: the width for the content.
    public static func compute(
        aspectRatios: [CGFloat?], tabCount: Int, isFiltered: Bool, width: CGFloat, slotHeight: CGFloat, metrics: TileMetrics
    ) -> SearchLayoutResult {
        guard !aspectRatios.isEmpty || tabCount > 0 else {
            return SearchLayoutResult(frames: [], contentHeight: metrics.messageHeight, sectionY: nil)
        }
        var frames: [CGRect] = []
        var y: CGFloat = 0
        if !aspectRatios.isEmpty {
            if isFiltered {
                var x: CGFloat = 0
                let height = metrics.tileHeight(slotHeight: slotHeight)
                for aspect in aspectRatios {
                    let tileWidth = metrics.tileWidth(aspect: aspect, slotHeight: slotHeight)
                    if x > 0, x + tileWidth > width {
                        x = 0
                        y += height + metrics.tileGap
                    }
                    frames.append(CGRect(x: x, y: y, width: tileWidth, height: height))
                    x += tileWidth + metrics.tileGap
                }
                y += height
            } else {
                var fixed = metrics
                fixed.slotHeights = [slotHeight]
                // As wide as the panel is now, so that nothing moves when the search starts.
                let space = CGSize(width: (width + 2 * metrics.panelPadding + 1) / metrics.maxWidthFraction, height: .greatestFiniteMagnitude)
                let layout = TileLayout.compute(aspectRatios: aspectRatios, visibleSize: space, metrics: fixed)
                let offset = ((width - layout.contentSize.width) / 2).rounded()
                frames = layout.frames.map { $0.offsetBy(dx: offset, dy: 0) }
                y = layout.contentSize.height
            }
        }
        guard tabCount > 0 else { return SearchLayoutResult(frames: frames, contentHeight: y, sectionY: nil) }
        let sectionY = frames.isEmpty ? 0 : y + metrics.tileGap
        y = sectionY + metrics.sectionHeight
        for _ in 0..<tabCount {
            frames.append(CGRect(x: 0, y: y, width: width, height: metrics.tabRowHeight))
            y += metrics.tabRowHeight
        }
        return SearchLayoutResult(frames: frames, contentHeight: y, sectionY: sectionY)
    }
}
