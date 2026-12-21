import AraCore
import CoreGraphics
import Testing
@testable import LayoutCore

// A: 1920 × 1080 with a 25 pt menu bar and a 75 pt Dock. B to its right, smaller. C to the right of B.
let screenA = LayoutScreen(id: 1, frame: CGRect(x: 0, y: 0, width: 1920, height: 1080), usable: CGRect(x: 0, y: 25, width: 1920, height: 980))
let screenB = LayoutScreen(id: 2, frame: CGRect(x: 1920, y: 100, width: 1440, height: 900), usable: CGRect(x: 1920, y: 100, width: 1440, height: 900))
let screenC = LayoutScreen(id: 3, frame: CGRect(x: 3360, y: 0, width: 1280, height: 1024), usable: CGRect(x: 3360, y: 0, width: 1280, height: 1024))
/// Above A.
let screenUp = LayoutScreen(id: 4, frame: CGRect(x: 200, y: -1200, width: 1600, height: 1200), usable: CGRect(x: 200, y: -1200, width: 1600, height: 1200))

func frame(_ placement: Placement, _ screen: LayoutScreen) -> CGRect { placement.frame(in: screen.usable)! }
func situation(_ placement: Placement, _ screen: LayoutScreen, before: RememberedFrame? = nil) -> LayoutSituation {
    let free = CGRect(x: screen.usable.minX + 100, y: screen.usable.minY + 100, width: 800, height: 500)
    return LayoutSituation(frame: placement.frame(in: screen.usable) ?? free, placement: placement, screen: screen, before: before)
}
func arranged(_ placement: Placement, _ screen: LayoutScreen) -> LayoutOutcome {
    .arrange(frame: frame(placement, screen), placement: placement, screen: screen)
}

@Suite struct FrameTests {
    @Test func halvesMeetExactlyOnOddWidths() {
        let usable = CGRect(x: 0, y: 25, width: 1511, height: 957)
        let left = Placement.half(.left).frame(in: usable)!, right = Placement.half(.right).frame(in: usable)!
        #expect(left == CGRect(x: 0, y: 25, width: 756, height: 957))
        #expect(right == CGRect(x: 756, y: 25, width: 755, height: 957))
        #expect(left.maxX == right.minX)
    }

    @Test func quartersSplitTheRows() {
        let usable = CGRect(x: 0, y: 25, width: 1511, height: 957)
        let top = Placement.quarter(.top, .right).frame(in: usable)!, bottom = Placement.quarter(.bottom, .right).frame(in: usable)!
        #expect(top == CGRect(x: 756, y: 25, width: 755, height: 479))
        #expect(bottom == CGRect(x: 756, y: 504, width: 755, height: 478))
    }

    @Test func fillIsTheUsableArea() {
        #expect(Placement.fill.frame(in: screenA.usable) == screenA.usable)
        #expect(Placement.free.frame(in: screenA.usable) == nil)
    }
}

@Suite struct StepTests {
    static let all = [screenA, screenB, screenC]

    // Every cell of the table in ux.md, on the middle screen B.
    @Test(arguments: [
        (Placement.free, Arrow.left, arranged(.half(.left), screenB)),
        (.free, .right, arranged(.half(.right), screenB)),
        (.free, .up, arranged(.fill, screenB)),
        (.free, .down, .minimize),
        (.fill, .left, arranged(.half(.left), screenB)),
        (.fill, .right, arranged(.half(.right), screenB)),
        (.fill, .up, .nothing),
        (.half(.left), .left, arranged(.half(.right), screenA)),
        (.half(.left), .up, arranged(.quarter(.top, .left), screenB)),
        (.half(.left), .down, arranged(.quarter(.bottom, .left), screenB)),
        (.half(.right), .right, arranged(.half(.left), screenC)),
        (.half(.right), .up, arranged(.quarter(.top, .right), screenB)),
        (.half(.right), .down, arranged(.quarter(.bottom, .right), screenB)),
        (.quarter(.top, .left), .left, arranged(.quarter(.top, .right), screenA)),
        (.quarter(.top, .left), .right, arranged(.quarter(.top, .right), screenB)),
        (.quarter(.top, .left), .up, arranged(.fill, screenB)),
        (.quarter(.top, .left), .down, arranged(.half(.left), screenB)),
        (.quarter(.top, .right), .left, arranged(.quarter(.top, .left), screenB)),
        (.quarter(.top, .right), .right, arranged(.quarter(.top, .left), screenC)),
        (.quarter(.top, .right), .up, arranged(.fill, screenB)),
        (.quarter(.top, .right), .down, arranged(.half(.right), screenB)),
        (.quarter(.bottom, .left), .left, arranged(.quarter(.bottom, .right), screenA)),
        (.quarter(.bottom, .left), .right, arranged(.quarter(.bottom, .right), screenB)),
        (.quarter(.bottom, .left), .up, arranged(.half(.left), screenB)),
        (.quarter(.bottom, .left), .down, .minimize),
        (.quarter(.bottom, .right), .left, arranged(.quarter(.bottom, .left), screenB)),
        (.quarter(.bottom, .right), .right, arranged(.quarter(.bottom, .left), screenC)),
        (.quarter(.bottom, .right), .up, arranged(.half(.right), screenB)),
        (.quarter(.bottom, .right), .down, .minimize),
    ] as [(Placement, Arrow, LayoutOutcome)])
    func everyCell(from placement: Placement, arrow: Arrow, expected: LayoutOutcome) {
        #expect(LayoutPlanner.step(LayoutKey(arrow), from: situation(placement, screenB), screens: Self.all) == expected)
    }

    @Test func theOppositeArrowGoesBackToBefore() {
        let before = RememberedFrame(frame: CGRect(x: 2000, y: 200, width: 600, height: 400), screen: screenB.id)
        for (placement, arrow) in [(Placement.half(.left), Arrow.right), (.half(.right), .left), (.fill, .down)] {
            let outcome = LayoutPlanner.step(LayoutKey(arrow), from: situation(placement, screenB, before: before), screens: Self.all)
            #expect(outcome == .arrange(frame: before.frame, placement: .free, screen: screenB))
        }
    }

    @Test func travelWrapsAroundAfterTheLastScreen() {
        #expect(LayoutPlanner.step(LayoutKey(.left), from: situation(.half(.left), screenA), screens: Self.all) == arranged(.half(.right), screenC))
        #expect(LayoutPlanner.step(LayoutKey(.right), from: situation(.half(.right), screenC), screens: Self.all) == arranged(.half(.left), screenA))
    }

    @Test func withOneScreenTravelIsTheOtherHalf() {
        #expect(LayoutPlanner.step(LayoutKey(.left), from: situation(.half(.left), screenA), screens: [screenA]) == arranged(.half(.right), screenA))
        #expect(LayoutPlanner.step(LayoutKey(.right), from: situation(.quarter(.top, .right), screenA), screens: [screenA]) == arranged(.quarter(.top, .left), screenA))
    }

    @Test func stackedScreensAreInTheRowToo() {
        // Up is above A, slightly to the right of A's centre: it comes after A in the row.
        let screens = [screenA, screenUp]
        #expect(LayoutPlanner.next(after: screenA, toward: .right, among: screens) == screenUp)
        #expect(LayoutPlanner.next(after: screenUp, toward: .right, among: screens) == screenA)
    }
}

@Suite struct OtherScreenTests {
    @Test func placementsAreKept() {
        let screens = [screenA, screenB, screenUp]
        #expect(LayoutPlanner.step(LayoutKey(.up, otherScreen: true), from: situation(.fill, screenA), screens: screens) == arranged(.fill, screenUp))
        #expect(LayoutPlanner.step(LayoutKey(.right, otherScreen: true), from: situation(.half(.left), screenA), screens: screens) == arranged(.half(.left), screenB))
        #expect(LayoutPlanner.step(LayoutKey(.down, otherScreen: true), from: situation(.quarter(.top, .right), screenUp), screens: screens) == arranged(.quarter(.top, .right), screenA))
    }

    @Test func aFreeWindowKeepsItsRelativeFrame() {
        let third = CGRect(x: 0, y: 25, width: 640, height: 980)
        let outcome = LayoutPlanner.step(
            LayoutKey(.right, otherScreen: true), from: LayoutSituation(frame: third, placement: .free, screen: screenA), screens: [screenA, screenB]
        )
        #expect(outcome == .arrange(frame: CGRect(x: 1920, y: 100, width: 480, height: 900), placement: .free, screen: screenB))
    }

    @Test func nothingThereIsRefused() {
        #expect(LayoutPlanner.step(LayoutKey(.right, otherScreen: true), from: situation(.fill, screenA), screens: [screenA]) == .refuse)
        #expect(LayoutPlanner.step(LayoutKey(.left, otherScreen: true), from: situation(.fill, screenA), screens: [screenA, screenB]) == .refuse)
        #expect(LayoutPlanner.step(LayoutKey(.down, otherScreen: true), from: situation(.fill, screenB), screens: [screenA, screenB, screenC]) == .refuse)
    }

    @Test func screensBesideComeBeforeScreensDiagonal() {
        // B is right of A; a diagonal screen further down and right must not win.
        let diagonal = LayoutScreen(id: 9, frame: CGRect(x: 1920, y: 1200, width: 800, height: 600), usable: CGRect(x: 1920, y: 1200, width: 800, height: 600))
        #expect(LayoutPlanner.neighbour(of: screenA, toward: .right, among: [screenA, diagonal, screenB]) == screenB)
        #expect(LayoutPlanner.neighbour(of: screenA, toward: .down, among: [screenA, diagonal, screenB]) == diagonal)
    }

    @Test func aGapInTheArrangementIsCrossed() {
        let far = LayoutScreen(id: 8, frame: CGRect(x: 2500, y: 0, width: 1000, height: 800), usable: CGRect(x: 2500, y: 0, width: 1000, height: 800))
        #expect(LayoutPlanner.neighbour(of: screenA, toward: .right, among: [screenA, far]) == far)
    }
}

@Suite struct RestoreTests {
    @Test func backOnAnotherScreenKeepsTheSizeAndRelativePlace() {
        // Centred on A's usable area, 600 × 400.
        let before = RememberedFrame(frame: CGRect(x: 660, y: 315, width: 600, height: 400), screen: screenA.id)
        let outcome = LayoutPlanner.restore(situation(.half(.left), screenB, before: before), screens: [screenA, screenB])
        #expect(outcome == .arrange(frame: CGRect(x: 2340, y: 350, width: 600, height: 400), placement: .free, screen: screenB))
    }

    @Test func nothingRememberedCentresTwoThirds() {
        let outcome = LayoutPlanner.restore(situation(.half(.left), screenA), screens: [screenA])
        #expect(outcome == .arrange(frame: CGRect(x: 320, y: 189, width: 1280, height: 653), placement: .free, screen: screenA))
    }

    @Test func aRememberedFrameIsPulledInside() {
        let before = RememberedFrame(frame: CGRect(x: 1700, y: 900, width: 600, height: 400), screen: screenA.id)
        let outcome = LayoutPlanner.restore(situation(.fill, screenA, before: before), screens: [screenA])
        #expect(outcome == .arrange(frame: CGRect(x: 1320, y: 605, width: 600, height: 400), placement: .free, screen: screenA))
    }
}

@Suite struct AlignTests {
    let target = Placement.half(.left).frame(in: screenA.usable)!

    @Test func aFixedSizeWindowSitsAgainstTheOuterEdge() {
        let placed = LayoutGeometry.align(size: CGSize(width: 700, height: 500), target: target, placement: .half(.left), usable: screenA.usable)
        #expect(placed == CGRect(x: 0, y: 265, width: 700, height: 500))
        let right = LayoutGeometry.align(size: CGSize(width: 700, height: 500), target: frame(.half(.right), screenA), placement: .half(.right), usable: screenA.usable)
        #expect(right.maxX == 1920)
    }

    @Test func quartersUseBothOuterEdges() {
        let quarter = frame(.quarter(.bottom, .right), screenA)
        let placed = LayoutGeometry.align(size: CGSize(width: 700, height: 300), target: quarter, placement: .quarter(.bottom, .right), usable: screenA.usable)
        #expect(placed.maxX == 1920 && placed.maxY == 1005)
    }

    @Test func aTooLargeWindowStaysOnItsScreen() {
        let placed = LayoutGeometry.align(size: CGSize(width: 1200, height: 980), target: frame(.half(.right), screenA), placement: .half(.right), usable: screenA.usable)
        #expect(placed == CGRect(x: 720, y: 25, width: 1200, height: 980))
    }

    @Test func fillCentres() {
        let placed = LayoutGeometry.align(size: CGSize(width: 1000, height: 600), target: screenA.usable, placement: .fill, usable: screenA.usable)
        #expect(placed == CGRect(x: 460, y: 215, width: 1000, height: 600))
    }
}
