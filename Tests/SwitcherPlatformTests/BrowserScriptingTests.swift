import AppKit
import SwitcherCore
import Testing
@testable import SwitcherPlatform

/// A browser that understands the object specifiers of Apple events, as a scriptable app does.
private final class FakeBrowser {
    struct Tab { var id: String; var title: String; var address: String }
    struct Window { var id: NSAppleEventDescriptor; var bounds: [Int32]; var active: Int; var tabs: [Tab] }

    let dialect: BrowserScripting.Dialect
    var windows: [Window]
    var log: [String] = []
    /// Answers like an app that hangs.
    var hangs = false
    /// Refuses to list the tabs of all windows at once.
    var refusesNesting = false
    var replyFrame: (([Int32]) -> NSAppleEventDescriptor)?

    init(_ dialect: BrowserScripting.Dialect, _ windows: [Window]) {
        self.dialect = dialect
        self.windows = windows
    }

    var scripting: BrowserScripting { BrowserScripting(dialect: dialect, pid: 1, send: { try self.answer($0) }) }

    private enum Node { case app, window(Int), tab(Int, Int), list([Node]), value(NSAppleEventDescriptor), property(Int, OSType) }
    private struct Refusal: Error {}
    private typealias Code = BrowserScripting.Code

    private func answer(_ event: NSAppleEventDescriptor) throws -> NSAppleEventDescriptor {
        if hangs { throw NSError(domain: NSOSStatusErrorDomain, code: -1712) }
        let reply = NSAppleEventDescriptor.record()
        do {
            switch event.eventID {
            case Code.getData:
                let object = try #require(event.paramDescriptor(forKeyword: Code.direct))
                reply.setDescriptor(try describe(resolve(object)), forKeyword: Code.direct)
            case Code.setData:
                let object = try #require(event.paramDescriptor(forKeyword: Code.direct)), value = try #require(event.paramDescriptor(forKeyword: Code.data))
                guard case .property(let window, let code) = try resolve(object, forSetting: true) else { throw Refusal() }
                if code == Code.currentTab, case .tab(_, let tab) = try resolve(value) {
                    windows[window].active = tab + 1
                } else if code == Code.activeTabIndex {
                    windows[window].active = Int(value.int32Value)
                } else if code == Code.index {
                    log.append("raise \(window)")
                }
            case Code.activate: log.append("activate")
            default: throw Refusal()
            }
        } catch is Refusal {
            reply.setDescriptor(NSAppleEventDescriptor(int32: -1728), forKeyword: Code.errorNumber)
        }
        return reply
    }

    private func resolve(_ object: NSAppleEventDescriptor, forSetting: Bool = false) throws -> Node {
        guard object.descriptorType == Code.object, let record = object.coerce(toDescriptorType: typeAERecord) else { return .app }
        let container = try resolve(try #require(record.forKeyword(Code.container)))
        let key = try #require(record.forKeyword(Code.key)), form = record.forKeyword(Code.form)?.enumCodeValue
        let want = record.forKeyword(Code.want)?.typeCodeValue
        func map(_ node: Node, _ body: (Node) throws -> Node) throws -> Node {
            guard case .list(let nodes) = node else { return try body(node) }
            return .list(try nodes.map { try map($0, body) })
        }
        if form == Code.property {
            let code = key.typeCodeValue
            if forSetting, case .window(let window) = container { return .property(window, code) }
            return try map(container) { try self.property(code, of: $0) }
        }
        if case .list = container, refusesNesting { throw Refusal() }
        return try map(container) { node in
            let elements: [Node]
            switch (node, want) {
            case (.app, Code.window): elements = self.windows.indices.map(Node.window)
            case (.window(let window), self.dialect == .safari ? Code.safariTab : Code.chromiumTab):
                elements = self.windows[window].tabs.indices.map { .tab(window, $0) }
            default: throw Refusal()
            }
            if form == Code.id {
                guard let index = self.windows.firstIndex(where: { $0.id.stringValue == key.stringValue && $0.id.descriptorType == key.descriptorType }) else { throw Refusal() }
                return elements[index]
            }
            if key.descriptorType == Code.ordinal { return .list(elements) }
            guard elements.indices.contains(Int(key.int32Value) - 1) else { throw Refusal() }
            return elements[Int(key.int32Value) - 1]
        }
    }

    private func property(_ code: OSType, of node: Node) throws -> Node {
        switch (node, code) {
        case (.window(let window), Code.id): return .value(windows[window].id)
        case (.window(let window), Code.bounds) where dialect == .chromium:
            return .value(replyFrame?(windows[window].bounds) ?? Self.list(windows[window].bounds.map { NSAppleEventDescriptor(int32: $0) }))
        case (.window(let window), Code.activeTabIndex) where dialect == .chromium: return .value(NSAppleEventDescriptor(int32: Int32(windows[window].active)))
        case (.window(let window), Code.currentTab) where dialect == .safari:
            return windows[window].tabs.isEmpty ? .value(NSAppleEventDescriptor(typeCode: Code.code("msng"))) : .tab(window, windows[window].active - 1)
        case (.value(let value), Code.index): return .value(value)
        case (.tab(_, let tab), Code.index) where dialect == .safari: return .value(NSAppleEventDescriptor(int32: Int32(tab + 1)))
        case (.tab(let window, let tab), Code.name):
            return .value(NSAppleEventDescriptor(string: windows[window].tabs[tab].title))
        case (.tab(let window, let tab), dialect == .safari ? Code.safariAddress : Code.chromiumAddress):
            let address = windows[window].tabs[tab].address
            return .value(address.isEmpty ? NSAppleEventDescriptor(typeCode: Code.code("msng")) : NSAppleEventDescriptor(string: address))
        case (.tab(let window, let tab), Code.id) where dialect == .chromium: return .value(NSAppleEventDescriptor(string: windows[window].tabs[tab].id))
        default: throw Refusal()
        }
    }

    private func describe(_ node: Node) throws -> NSAppleEventDescriptor {
        switch node {
        case .value(let value): value
        case .list(let nodes): Self.list(try nodes.map(describe))
        default: throw Refusal()
        }
    }

    static func list(_ values: [NSAppleEventDescriptor]) -> NSAppleEventDescriptor {
        let list = NSAppleEventDescriptor.list()
        for (index, value) in values.enumerated() { list.insert(value, at: index + 1) }
        return list
    }
}

private func tab(_ id: String, _ title: String, _ address: String = "x.org") -> FakeBrowser.Tab { .init(id: id, title: title, address: address) }

private func safari() -> FakeBrowser {
    FakeBrowser(.safari, [
        .init(id: NSAppleEventDescriptor(int32: 11), bounds: [0, 0, 10, 10], active: 2, tabs: [tab("", "A", "a.org"), tab("", "B", "b.org")]),
        .init(id: NSAppleEventDescriptor(int32: 12), bounds: [0, 0, 10, 10], active: 1, tabs: [tab("", "Start", "")]),
    ])
}

private func chrome() -> FakeBrowser {
    FakeBrowser(.chromium, [
        .init(id: NSAppleEventDescriptor(string: "701"), bounds: [10, 20, 810, 620], active: 1, tabs: [tab("t1", "A", "a.org"), tab("t2", "B", "b.org")]),
        .init(id: NSAppleEventDescriptor(string: "702"), bounds: [50, 20, 850, 620], active: 2, tabs: [tab("t3", "C", "c.org"), tab("t4", "D", "d.org")]),
    ])
}

private func browser(_ dialect: BrowserScripting.Dialect, _ windows: [WindowSnapshot]) -> BrowserTabService.Browser {
    .init(pid: 5, bundleID: "b", name: "Browser", dialect: dialect, windows: windows)
}

@Suite struct BrowserScriptingTests {
    @Test func readsSafari() throws {
        let windows = try safari().scripting.windows()
        #expect(windows.map(\.id) == [.number(11), .number(12)] && windows.map(\.active) == [2, 1])
        #expect(windows[0].tabs.map(\.title) == ["A", "B"] && windows[0].tabs.map(\.address) == ["a.org", "b.org"])
        #expect(windows[1].tabs == [.init(identity: nil, title: "Start", address: "")], "a start page has no address")
    }

    @Test func readsChromium() throws {
        let windows = try chrome().scripting.windows()
        #expect(windows.map(\.id) == [.text("701"), .text("702")] && windows.map(\.active) == [1, 2])
        #expect(windows[1].tabs.map(\.identity) == ["t3", "t4"])
        #expect(windows[0].frame == CGRect(x: 10, y: 20, width: 800, height: 600))
    }

    @Test func readsOldRectangles() {
        var numbers: [Int16] = [20, 10, 620, 810]
        let value = NSAppleEventDescriptor(descriptorType: typeQDRectangle, bytes: &numbers, length: 8)
        #expect(value.flatMap(BrowserScripting.frame) == CGRect(x: 10, y: 20, width: 800, height: 600))
    }

    @Test func aWindowWithoutTabsDoesNotSpoilTheOthers() throws {
        let fake = safari()
        fake.windows.insert(.init(id: NSAppleEventDescriptor(int32: 9), bounds: [0, 0, 1, 1], active: 0, tabs: []), at: 0)
        fake.refusesNesting = true
        let windows = try fake.scripting.windows()
        #expect(windows.map(\.tabs.count) == [0, 2, 1] && windows.map(\.active) == [nil, 2, 1])
    }

    @Test func noWindowsAndNoAnswerAreNotTheSame() throws {
        let fake = chrome()
        fake.windows = []
        #expect(try fake.scripting.windows().isEmpty)
        fake.hangs = true
        #expect(throws: BrowserScripting.Failure.noAnswer(-1712)) { try fake.scripting.windows() }
    }

    @Test(arguments: [BrowserScripting.Dialect.safari, .chromium]) func selectsATabThatMoved(dialect: BrowserScripting.Dialect) throws {
        let fake = dialect == .safari ? safari() : chrome()
        let found = try fake.scripting.windows()
        let tabs = browser(dialect, []).tabs(from: found, frames: [:])
        let target = tabs[0]
        fake.windows[0].tabs.insert(tab("t9", "New", "new.org"), at: 0)
        #expect(try fake.scripting.select(target, raisesWindow: false))
        #expect(fake.windows[0].active == 2 && fake.log.isEmpty)
        #expect(try fake.scripting.select(target, raisesWindow: true))
        #expect(fake.log == ["raise 0", "activate"])
    }

    @Test func aTabThatIsGoneChangesNothing() throws {
        let fake = chrome()
        let target = browser(.chromium, []).tabs(from: try fake.scripting.windows(), frames: [:])[1]
        fake.windows[0].tabs.removeLast()
        #expect(try !fake.scripting.select(target, raisesWindow: false) && fake.windows[0].active == 1)
    }

    @Test func tabsKnowTheirWindow() throws {
        func window(_ id: UInt32, _ title: String) -> WindowSnapshot { WindowSnapshot(id: WindowID(id), pid: 5, appName: "Browser", title: title) }
        let safariTabs = browser(.safari, [window(11, "B")]).tabs(from: try safari().scripting.windows(), frames: [:])
        #expect(safariTabs.map(\.window) == [WindowID(11), WindowID(11), nil])
        #expect(safariTabs.map(\.isActive) == [false, true, true] && safariTabs.map(\.position) == [1, 2, 1])
        let chromeTabs = browser(.chromium, [window(31, "D - Google Chrome"), window(32, "A - Google Chrome")]).tabs(
            from: try chrome().scripting.windows(),
            frames: [WindowID(31): CGRect(x: 50, y: 20, width: 800, height: 600), WindowID(32): CGRect(x: 10, y: 20, width: 800, height: 600)]
        )
        #expect(chromeTabs.map(\.window) == [32, 32, 31, 31].map(WindowID.init))
    }
}
