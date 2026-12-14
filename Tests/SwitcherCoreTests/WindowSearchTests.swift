import CoreGraphics
import Foundation
import Testing
@testable import SwitcherCore

private func window(_ id: UInt32, _ app: String, _ title: String) -> WindowSnapshot {
    WindowSnapshot(id: WindowID(id), pid: Int32(id), appName: app, title: title)
}

private func tab(
    _ position: Int, _ title: String, _ address: String, window: UInt32? = 9, isActive: Bool = false, identity: String? = nil
) -> BrowserTab {
    BrowserTab(
        pid: 9, browserName: "Safari", bundleID: "com.apple.Safari", browserWindow: .number(9),
        window: window.map(WindowID.init), position: position, identity: identity, title: title, address: address, isActive: isActive
    )
}

private let windows = [
    window(1, "Mail", "Inbox — 3 unread"), window(2, "Notes", "Shopping list"), window(3, "Pages", "Résumé final"),
    window(4, "Visual Studio Code", ""), window(9, "Safari", "Apple"),
]

private func found(_ query: String, tabs: [BrowserTab] = []) -> [UInt32] {
    WindowSearch.run(query, windows: windows, tabs: tabs).windows.map(\.window.id.raw)
}

@Suite struct WindowSearchTests {
    @Test func withoutTextEverythingIsListedAsUsual() {
        for query in ["", "   "] {
            let results = WindowSearch.run(query, windows: windows, tabs: [tab(1, "A", "b")])
            #expect(results.windows.map(\.window.id.raw) == [1, 2, 3, 4, 9] && results.tabs.isEmpty && results.best == nil && !results.isFiltered)
        }
    }

    @Test func everyWordMustBeFoundInTitleOrApp() {
        #expect(found("mail inbox") == [1])
        #expect(found("inbox notes") == [])
        #expect(found("LIST") == [2])
        #expect(found("resume") == [3], "accents do not matter")
        #expect(found("vsc") == [4], "initials")
        #expect(found("npp") == [])
    }

    @Test func betterPlacesRankHigherAndRecentWindowsWinTies() {
        let windows = [window(1, "A", "reprint"), window(2, "A", "the print"), window(3, "A", "printer"), window(4, "A", "print"), window(5, "Printer", "x"), window(6, "A", "printing")]
        #expect(WindowSearch.run("print", windows: windows, tabs: []).windows.map(\.window.id.raw) == [4, 3, 6, 5, 2, 1])
    }

    @Test func matchesAreMarked() throws {
        let match = try #require(WindowSearch.run("ox 3", windows: windows, tabs: []).windows.first)
        let title = match.window.displayTitle
        #expect(match.titleRanges.map { String(title[$0]) } == ["ox", "3"])
        let overlapping = try #require(WindowSearch.run("shop shopping", windows: windows, tabs: []).windows.first)
        #expect(overlapping.titleRanges.count == 1)
    }

    @Test func tabsAreFoundByTitleAndAddress() {
        let tabs = [tab(1, "Pull requests", "https://github.com/pulls"), tab(2, "News", "https://www.example.org/github/"), tab(3, "", "")]
        let results = WindowSearch.run("github", windows: windows, tabs: tabs)
        #expect(results.tabs.map(\.tab.position) == [1, 2])
        #expect(results.best == 0 && results.tab(at: 0)?.position == 1)
        for query in ["https://github.com/pulls", "https://github.com/pulls/", "www.github.com", "www.github.com/", "pull github", "PULLS"] {
            #expect(WindowSearch.run(query, windows: windows, tabs: tabs).tabs.map(\.tab.position) == [1], "\(query)")
        }
        #expect(tabs[1].displayAddress == "example.org/github")
        #expect(tabs[2].displayTitle == "Untitled")
    }

    @Test func anAddressIsFoundAtEveryStepOfTypingIt() {
        let tabs = [tab(1, "News", "https://www.example.com/blog/")]
        let address = "https://www.example.com/blog/"
        for length in 1...address.count {
            #expect(WindowSearch.run(String(address.prefix(length)), windows: [], tabs: tabs).tabs.count == 1, "\(address.prefix(length))")
        }
        for length in 1...("www.example.com/".count) {
            #expect(WindowSearch.run(String("www.example.com/".prefix(length)), windows: [], tabs: tabs).tabs.count == 1)
        }
        #expect(WindowSearch.run("https://other", windows: [], tabs: tabs).tabs.isEmpty)
        #expect(WindowSearch.run("https://", windows: windows, tabs: tabs).windows.isEmpty, "it is something to look for")
    }

    @Test func hugeAddressesAreCut() {
        let page = tab(1, "Page", "data:text/html," + String(repeating: "x", count: 500_000))
        #expect(page.displayAddress.count == 500)
        #expect(WindowSearch.run("page", windows: [], tabs: [page]).tabs.count == 1)
    }

    @Test func aWindowFoundByItsAppSaysSo() throws {
        let caption = try #require(WindowSearch.run("note", windows: windows, tabs: []).windows.first).caption
        #expect(caption.text == "Notes — Shopping list" && caption.ranges.map { String(caption.text[$0]) } == ["Note"])
        #expect(try #require(WindowSearch.run("shop", windows: windows, tabs: []).windows.first).caption.text == "Shopping list")
    }

    @Test func theActiveTabOfAnUnknownWindowIsNotListedTwice() {
        let chrome = [window(9, "Google Chrome", "Apple - Google Chrome")]
        #expect(WindowSearch.run("apple", windows: chrome, tabs: [tab(1, "Apple", "apple.com", window: nil, isActive: true)]).tabs.isEmpty)
    }

    @Test func theBestIsSelectedAndAWindowWinsATie() {
        let windows = [window(1, "A", "reprint")]
        #expect(WindowSearch.run("print", windows: windows, tabs: [tab(1, "Printers", "x.org")]).best == 1)
        #expect(WindowSearch.run("print", windows: windows, tabs: [tab(1, "Sprint", "x.org")]).best == 0)
    }

    @Test func theActiveTabIsNotListedBesideItsWindow() {
        let active = tab(1, "Apple", "https://apple.com", isActive: true)
        #expect(WindowSearch.run("apple", windows: windows, tabs: [active]).tabs.isEmpty)
        #expect(WindowSearch.run("apple.com", windows: windows, tabs: [active]).tabs.count == 1, "the window is not found by address")
    }

    @Test func resultsAreFoundAgain() throws {
        let old = WindowSearch.run("e", windows: windows, tabs: [tab(1, "News", "e.org")])
        let last = try #require(old.identity(at: old.count - 1))
        let new = WindowSearch.run("e", windows: Array(windows.dropFirst()), tabs: [tab(1, "News", "e.org")])
        #expect(new.index(of: last) == new.count - 1)
        #expect(old.identity(at: old.count) == nil)
    }

    @Test func aTabThatMovedIsFoundAgain() {
        let named = tab(2, "B", "b.org", identity: "t2")
        #expect(named.place(amongIdentities: ["t9", "t1", "t2"], addresses: [], titles: []) == 3)
        #expect(named.place(amongIdentities: ["t9"], addresses: ["b.org"], titles: ["B"]) == nil, "it is gone")
        let plain = tab(2, "B", "b.org")
        #expect(plain.place(amongIdentities: [], addresses: ["a.org", "b.org"], titles: ["A", "New title"]) == 2)
        #expect(plain.place(amongIdentities: [], addresses: ["b.org", "a.org", "b.org"], titles: ["C", "A", "B"]) == 3)
        #expect(plain.place(amongIdentities: [], addresses: ["a.org"], titles: ["A"]) == nil)
        #expect(tab(1, "Start", "").place(amongIdentities: [], addresses: ["", ""], titles: ["x", "Start"]) == 2)
    }

    @Test func manyWindowsAndTabsAreSearchedWithinAFrame() {
        let windows = (0..<40).map { window(UInt32($0), "Some Application", "A fairly ordinary window title number \($0)") }
        let tabs = (0..<300).map { tab($0, "The title of an article on some site, part \($0)", "https://www.example.org/articles/2026/section/\($0)?id=abcdef") }
        let clock = ContinuousClock()
        let times = (0..<5).map { _ in clock.measure { _ = WindowSearch.run("title part 2", windows: windows, tabs: tabs) } }
        // Debug builds are several times slower than the app.
        #expect(times.min()! < .milliseconds(80), "\(times.min()!)")
        print("search 40 + 300:", times.min()!)
    }
}

@Suite struct BrowserWindowPairingTests {
    private func described(_ id: String, x: CGFloat, _ title: String) -> BrowserWindowPairing.Described {
        .init(id: .text(id), frame: CGRect(x: x, y: 0, width: 800, height: 600), title: title)
    }
    private func listed(_ id: UInt32, x: CGFloat?, _ title: String) -> BrowserWindowPairing.Listed {
        .init(id: WindowID(id), frame: x.map { CGRect(x: $0, y: 0, width: 800, height: 600) }, title: title)
    }

    @Test func byFrameThenTitle() {
        let pairs = BrowserWindowPairing.pair(
            [described("a", x: 0, "Same"), described("b", x: 0, "Other"), described("c", x: 50, "Same")],
            with: [listed(1, x: 50, "Same - Google Chrome"), listed(2, x: 0, "Other - Google Chrome – Work"), listed(3, x: 0, "Same - Google Chrome")]
        )
        #expect(pairs == [.text("a"): WindowID(3), .text("b"): WindowID(2), .text("c"): WindowID(1)])
    }

    @Test func aTitleThatChangedMeanwhileDoesNotMatter() {
        #expect(BrowserWindowPairing.pair([described("a", x: 0, "New")], with: [listed(1, x: 1, "Old")]) == [.text("a"): WindowID(1)])
        #expect(BrowserWindowPairing.pair([described("a", x: 0, "T")], with: [listed(1, x: nil, "T - Brave")]) == [.text("a"): WindowID(1)])
    }

    @Test func aTitleThatStartsAnotherIsNotTakenForIt() {
        let pairs = BrowserWindowPairing.pair(
            [described("a", x: 0, "Pull requests"), described("b", x: 0, "Pull requests - repo")],
            with: [listed(1, x: 0, "Pull requests - repo - Google Chrome"), listed(2, x: 0, "Pull requests - Google Chrome")]
        )
        #expect(pairs == [.text("a"): WindowID(2), .text("b"): WindowID(1)])
    }

    @Test func twinsAreNotGuessed() {
        #expect(BrowserWindowPairing.pair([described("a", x: 0, "T"), described("b", x: 0, "T")], with: [listed(1, x: 0, "T"), listed(2, x: 0, "T")]).isEmpty)
    }
}

@Suite struct AppSearchTests {
    private let apps = [WindowSnapshot(app: AppFacts(pid: 20, name: "Photos")), WindowSnapshot(app: AppFacts(pid: 21, name: "Phone"))]

    @Test func appsComeAfterWindowsAndBeforeTabs() {
        let windows = [window(1, "Pages", "My photo"), window(2, "Mail", "Photo")]
        let results = WindowSearch.run("photo", windows: windows, apps: apps, tabs: [tab(1, "Photo tips", "x.org")])
        #expect(results.windows.map(\.window.appName) == ["Mail", "Pages", "Photos"] && results.tabs.count == 1 && results.best == 0)
    }

    @Test func aBetterAppIsSelectedAndAnEqualOneIsNot() {
        let inside = WindowSearch.run("pho", windows: [window(1, "Mail", "Siphon")], apps: apps, tabs: [])
        #expect(inside.best == 1)
        let byName = WindowSearch.run("pho", windows: [window(1, "Phonetics", "Lesson 3")], apps: apps, tabs: [])
        #expect(byName.best == 0, "a window found by its app's name is as good as an app found by its own")
        #expect(byName.windows[1].caption.ranges.count == 1, "what matched is highlighted")
        let equal = WindowSearch.run("pho", windows: [window(1, "Phonetics", "Phonetics")], apps: apps, tabs: [])
        #expect(equal.best == 0)
    }

    @Test func withoutTextTheyAreNotShown() {
        #expect(WindowSearch.run("", windows: windows, apps: apps, tabs: []).windows.count == windows.count)
    }
}

