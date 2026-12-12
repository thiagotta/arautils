import CoreGraphics
import Testing
@testable import SwitcherCore

@Suite struct TileLayoutTests {
    private let screen = CGSize(width: 1512, height: 944)
    private let metrics = TileMetrics()

    private func layout(_ count: Int, aspect: CGFloat? = nil, screen: CGSize? = nil) -> TileLayoutResult {
        TileLayout.compute(aspectRatios: Array(repeating: aspect, count: count), visibleSize: screen ?? self.screen)
    }

    @Test func emptyUsesTheEmptyStateSize() {
        let result = layout(0)
        #expect(result.panelSize == metrics.emptyPanelSize)
        #expect(result.frames.isEmpty)
    }

    @Test func fewWindowsMakeASingleSnugRow() {
        let result = layout(3)
        let tileWidth = metrics.tileWidth(aspect: nil, slotHeight: 112)
        #expect(result.rowCount == 1)
        #expect(result.slotHeight == 112)
        #expect(result.frames.count == 3)
        #expect(result.contentSize.width == 3 * tileWidth + 2 * metrics.tileGap)
        #expect(result.panelSize.width == result.contentSize.width + 2 * metrics.panelPadding)
        #expect(result.panelSize.height == metrics.tileHeight(slotHeight: 112) + 2 * metrics.panelPadding)
        #expect(result.frames[1].minX == tileWidth + metrics.tileGap)
        #expect(!result.scrolls)
    }

    @Test func tilesNeverOverlapAndStayInsideTheContent() {
        for count in [1, 2, 7, 13, 40, 120] {
            let result = layout(count)
            for (i, a) in result.frames.enumerated() {
                #expect(a.minX >= 0 && a.maxX <= result.contentSize.width + 0.5)
                #expect(a.minY >= 0 && a.maxY <= result.contentSize.height + 0.5)
                for b in result.frames[(i + 1)...] { #expect(!a.intersects(b)) }
            }
        }
    }

    @Test func manyWindowsWrapIntoCentredBalancedRows() {
        let result = layout(9)
        #expect(result.rowCount == 2)
        let rows = Dictionary(grouping: result.frames, by: \.minY)
        let sizes = rows.values.map(\.count).sorted()
        #expect(sizes == [4, 5], "rows are balanced rather than 8 + 1")
        for row in rows.values {
            let left = row.map(\.minX).min()!
            let right = result.contentSize.width - row.map(\.maxX).max()!
            #expect(abs(left - right) <= 1, "each row is centred")
        }
    }

    @Test func panelStaysWithinTheScreenShare() {
        for count in [1, 9, 40, 200] {
            let result = layout(count)
            #expect(result.panelSize.width <= screen.width * 0.9)
            #expect(result.panelSize.height <= screen.height * 0.8)
        }
    }

    @Test func tileSizeStepsDownBeforeScrolling() {
        let large = layout(20)
        #expect(large.slotHeight == 112)
        let medium = layout(36)
        #expect(medium.slotHeight < 112)
        #expect(!medium.scrolls)
    }

    @Test func overflowScrollsAtTheSmallestSize() {
        let result = layout(200)
        #expect(result.slotHeight == 72)
        #expect(result.scrolls)
        #expect(result.contentSize.height > result.panelSize.height)
    }

    @Test func aspectRatioIsClampedSoTilesStayUsable() {
        let wide = metrics.tileWidth(aspect: 10, slotHeight: 100)
        let tall = metrics.tileWidth(aspect: 0.1, slotHeight: 100)
        #expect(wide == CGFloat(236))
        #expect(tall == CGFloat(116))
    }

    @Test func movingBetweenRowsPicksTheNearestTile() {
        let result = layout(9) // rows of 5 and 4
        let frames = result.frames
        #expect(TileLayout.index(from: 0, movingRows: 1, in: frames) == 5)
        #expect(TileLayout.index(from: 4, movingRows: 1, in: frames) == 8)
        #expect(TileLayout.index(from: 8, movingRows: -1, in: frames) != nil)
        #expect(TileLayout.index(from: 0, movingRows: -1, in: frames) == nil)
        #expect(TileLayout.index(from: 8, movingRows: 1, in: frames) == nil)
    }
}
