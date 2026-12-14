import AppKit
import SwitcherCore
import Testing
@testable import SwitcherUI

@MainActor @Suite struct TileViewTests {
    private func tile(showsPictures: Bool) -> TileView {
        let tile = TileView(frame: NSRect(x: 0, y: 0, width: 184, height: 156))
        tile.configure(
            window: WindowSnapshot(id: WindowID(1), pid: 1, appName: "App", title: "Window"), icon: nil,
            showsPictures: showsPictures, thumbnail: nil, slotHeight: 112, position: 1, total: 1
        )
        tile.layoutSubtreeIfNeeded()
        return tile
    }

    @Test func nothingMovesWhenAPictureArrives() throws {
        let tile = tile(showsPictures: true)
        let icon = tile.cornerIcon.frame, label = tile.label.frame
        #expect(!tile.cornerIcon.isHidden && icon.width == 44 && label.minX >= icon.maxX)
        tile.thumbnail = SwitcherFixtures.thumbnails(for: SwitcherFixtures.windows(1)).values.first
        #expect(tile.thumbnail != nil)
        tile.needsLayout = true
        tile.layoutSubtreeIfNeeded()
        #expect(tile.cornerIcon.frame == icon && tile.label.frame == label && !tile.cornerIcon.isHidden)
    }

    @Test func theDesktopBadgeShowsOnlyForAnotherDesktop() {
        let badge = DesktopBadgeView()
        #expect(badge.isHidden && badge.width == 0)
        badge.desktop = 2
        #expect(!badge.isHidden && badge.width == 23 && badge.toolTip == "Desktop 2")
        badge.desktop = 12
        let narrowest: CGFloat = 72 * 1.2
        #expect(badge.width > 23 && badge.width <= narrowest - 12 - BadgeView.side - 4, "fits beside a state badge")
        badge.desktop = nil
        #expect(badge.isHidden)
    }

    @Test func withoutPicturesTheTitleHasTheWholeRow() {
        let tile = tile(showsPictures: false)
        #expect(tile.cornerIcon.isHidden && tile.label.frame.minX == 8)
    }

    @Test func theCountSitsOnTheIconAndNeverReachesTheTitle() {
        for text in ["3", "999+"] {
            let tile = tile(showsPictures: true)
            let icon = tile.cornerIcon.frame, label = tile.label.frame
            tile.showState(of: WindowSnapshot(id: WindowID(1), pid: 1, appName: "App", title: "Window"), position: 1, total: 1, count: text)
            tile.layoutSubtreeIfNeeded()
            #expect(!tile.countBadge.isHidden && tile.countBadge.frame.maxX == icon.maxX + 4 && tile.countBadge.frame.intersects(icon))
            #expect(tile.countBadge.frame.maxX <= label.minX && tile.label.frame == label && tile.cornerIcon.frame == icon)
            #expect(tile.accessibilityLabel()?.contains("new item") == (text == "3"))
        }
    }

    @Test func anAppHasItsIconInTheMiddleAndNoButtons() {
        let tile = tile(showsPictures: true)
        tile.showsControls = true
        #expect(tile.accessibilityCustomActions()?.count == 5)
        tile.configure(
            window: WindowSnapshot(app: AppFacts(pid: 1, name: "Notes")), icon: nil, showsPictures: true, thumbnail: nil,
            slotHeight: 112, position: 1, total: 1
        )
        tile.layoutSubtreeIfNeeded()
        #expect(tile.cornerIcon.isHidden && tile.label.frame.minX == 8 && tile.accessibilityCustomActions()?.count == 2)
        #expect(tile.control(at: NSPoint(x: 20, y: 24)) == nil)
    }
}
