import AppKit
import CoreServices
import SwitcherCore

/// Reads and changes tabs through a browser's scripting interface.
///
/// The Apple events are put together here instead of by AppleScript, whose component belongs on the
/// main thread. Everything here blocks until the browser answers; never call it on the main thread.
struct BrowserScripting {
    /// How a family of browsers names things.
    enum Dialect: Sendable { case safari, chromium }

    enum Failure: Error, Equatable {
        /// The browser did not answer in time, is gone, or refused.
        case noAnswer(Int)
        /// It answered that it cannot do this.
        case refused(Int)
    }

    struct Window: Equatable {
        var id: BrowserWindowID
        /// In the coordinates of the WindowServer; not asked of Safari, whose window ids are the
        /// WindowServer's own.
        var frame: CGRect?
        var tabs: [Tab]
        /// The place of the active tab, starting at 1.
        var active: Int?
    }

    struct Tab: Equatable {
        var identity: String?
        var title: String
        var address: String
    }

    let dialect: Dialect
    /// Delivers an event and returns the reply.
    let send: (NSAppleEventDescriptor) throws -> NSAppleEventDescriptor
    private let target: NSAppleEventDescriptor

    /// How long a browser may take for one answer.
    static let patience: TimeInterval = 1

    init(dialect: Dialect, pid: pid_t, send: ((NSAppleEventDescriptor) throws -> NSAppleEventDescriptor)? = nil) {
        self.dialect = dialect
        target = NSAppleEventDescriptor(processIdentifier: pid)
        self.send = send ?? { event in
            try event.sendEvent(options: [.waitForReply, .neverInteract, .dontRecord], timeout: Self.patience)
        }
    }

    // MARK: Reading

    func windows() throws -> [Window] {
        let all = every(Code.window, in: .null())
        let ids = try list(get(property(Code.id, of: all))).map(Self.windowID)
        guard !ids.isEmpty else { return [] }

        let tabs = every(tabClass, in: all)
        let titles = try texts(Code.name, of: tabs, windows: ids)
        let addresses = try texts(address, of: tabs, windows: ids)
        let identities = dialect == .chromium ? try texts(Code.id, of: tabs, windows: ids) : []
        var active = try optional { list(try get(activeIndex(of: all))).map(Self.number) } ?? []
        // One window without tabs can spoil the answer for all.
        if active.count != ids.count {
            active = try ids.map { id in try id.flatMap { id in try optional { Self.number(try get(activeIndex(of: window(id)))) } ?? nil } }
        }
        let frames = dialect == .chromium ? try optional { list(try get(property(Code.bounds, of: all))).map(Self.frame) } ?? [] : []

        func at<Element>(_ list: [Element], _ index: Int) -> Element? { list.indices.contains(index) ? list[index] : nil }
        return ids.enumerated().compactMap { index, id in
            guard let id else { return nil }
            let windowTitles = at(titles, index) ?? [], windowAddresses = at(addresses, index) ?? [], windowIdentities = at(identities, index) ?? []
            // A tab may have come or gone between two answers.
            let count = min(windowTitles.count, windowAddresses.count)
            return Window(
                id: id, frame: at(frames, index) ?? nil,
                tabs: (0..<count).map { Tab(identity: at(windowIdentities, $0), title: windowTitles[$0], address: windowAddresses[$0]) },
                active: at(active, index) ?? nil
            )
        }
    }

    /// A text of every tab, by window. Asks for all at once, and if some window has no tabs at all
    /// and spoils that, for one window after the other.
    private func texts(_ code: OSType, of tabs: NSAppleEventDescriptor, windows: [BrowserWindowID?]) throws -> [[String]] {
        if let all = try optional({ try get(property(code, of: tabs)) }) {
            let lists = list(all)
            if lists.count == windows.count { return lists.map { list($0).map(Self.text) } }
        }
        return try windows.map { id in
            guard let id else { return [] }
            return try optional { list(try get(property(code, of: every(tabClass, in: window(id))))).map(Self.text) } ?? []
        }
    }

    // MARK: Changing

    /// Makes a tab the active one of its window. Returns false when it is gone.
    func select(_ tab: BrowserTab, raisesWindow: Bool) throws -> Bool {
        let window = window(tab.browserWindow)
        func texts(_ code: OSType) throws -> [String] {
            list(try get(property(code, of: every(tabClass, in: window)))).map(Self.text)
        }
        // Only what finding it again takes.
        let identities = tab.identity == nil ? [] : try texts(Code.id)
        let byIdentity = !identities.isEmpty
        let place = tab.place(
            amongIdentities: identities, addresses: byIdentity ? [] : try texts(address), titles: byIdentity ? [] : try texts(Code.name)
        )
        if let place {
            switch dialect {
            case .chromium: try set(property(Code.activeTabIndex, of: window), to: NSAppleEventDescriptor(int32: Int32(place)))
            case .safari: try set(property(Code.currentTab, of: window), to: element(tabClass, at: place, in: window))
            }
        }
        if raisesWindow {
            try set(property(Code.index, of: window), to: NSAppleEventDescriptor(int32: 1))
            try perform(event(Code.miscellaneous, Code.activate))
        }
        return place != nil
    }

    // MARK: Events

    private func get(_ object: NSAppleEventDescriptor) throws -> NSAppleEventDescriptor {
        let event = event(Code.core, Code.getData)
        event.setParam(object, forKeyword: Code.direct)
        // Without a result the answer is an empty list.
        return try perform(event).paramDescriptor(forKeyword: Code.direct) ?? .list()
    }

    private func set(_ object: NSAppleEventDescriptor, to value: NSAppleEventDescriptor) throws {
        let event = event(Code.core, Code.setData)
        event.setParam(object, forKeyword: Code.direct)
        event.setParam(value, forKeyword: Code.data)
        try perform(event)
    }

    private func event(_ eventClass: OSType, _ id: OSType) -> NSAppleEventDescriptor {
        NSAppleEventDescriptor(
            eventClass: eventClass, eventID: id, targetDescriptor: target,
            returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID)
        )
    }

    @discardableResult
    private func perform(_ event: NSAppleEventDescriptor) throws -> NSAppleEventDescriptor {
        let reply: NSAppleEventDescriptor
        do {
            reply = try send(event)
        } catch {
            throw Failure.noAnswer((error as NSError).code)
        }
        if let code = reply.paramDescriptor(forKeyword: Code.errorNumber)?.int32Value, code != 0 { throw Failure.refused(Int(code)) }
        return reply
    }

    /// Nil when the browser says it cannot do this; silence is passed on.
    private func optional<Value>(_ body: () throws -> Value) throws -> Value? {
        do { return try body() } catch Failure.refused { return nil }
    }

    // MARK: Objects

    private var tabClass: OSType { dialect == .safari ? Code.safariTab : Code.chromiumTab }
    private var address: OSType { dialect == .safari ? Code.safariAddress : Code.chromiumAddress }

    private func activeIndex(of window: NSAppleEventDescriptor) -> NSAppleEventDescriptor {
        switch dialect {
        case .safari: property(Code.index, of: property(Code.currentTab, of: window))
        case .chromium: property(Code.activeTabIndex, of: window)
        }
    }

    private func window(_ id: BrowserWindowID) -> NSAppleEventDescriptor {
        let key = switch id {
        case .number(let number): NSAppleEventDescriptor(int32: number)
        case .text(let text): NSAppleEventDescriptor(string: text)
        }
        return specifier(Code.window, form: Code.id, key: key, in: .null())
    }

    private func every(_ type: OSType, in container: NSAppleEventDescriptor) -> NSAppleEventDescriptor {
        var all = Code.all
        let key = NSAppleEventDescriptor(descriptorType: Code.ordinal, bytes: &all, length: MemoryLayout<OSType>.size) ?? .null()
        return specifier(type, form: Code.byIndex, key: key, in: container)
    }

    private func element(_ type: OSType, at index: Int, in container: NSAppleEventDescriptor) -> NSAppleEventDescriptor {
        specifier(type, form: Code.byIndex, key: NSAppleEventDescriptor(int32: Int32(index)), in: container)
    }

    private func property(_ code: OSType, of object: NSAppleEventDescriptor) -> NSAppleEventDescriptor {
        specifier(Code.property, form: Code.property, key: NSAppleEventDescriptor(typeCode: code), in: object)
    }

    private func specifier(_ want: OSType, form: OSType, key: NSAppleEventDescriptor, in container: NSAppleEventDescriptor) -> NSAppleEventDescriptor {
        let record = NSAppleEventDescriptor.record()
        record.setDescriptor(NSAppleEventDescriptor(typeCode: want), forKeyword: Code.want)
        record.setDescriptor(NSAppleEventDescriptor(enumCode: form), forKeyword: Code.form)
        record.setDescriptor(key, forKeyword: Code.key)
        record.setDescriptor(container, forKeyword: Code.container)
        return record.coerce(toDescriptorType: Code.object) ?? record
    }

    // MARK: Values

    private func list(_ value: NSAppleEventDescriptor) -> [NSAppleEventDescriptor] {
        // A single value can come without a list around it.
        guard value.descriptorType == Code.list else { return value.descriptorType == Code.nothing ? [] : [value] }
        return (0..<value.numberOfItems).compactMap { value.atIndex($0 + 1) }
    }

    private static func isMissing(_ value: NSAppleEventDescriptor) -> Bool { value.descriptorType == Code.type || value.descriptorType == Code.nothing }
    private static func text(_ value: NSAppleEventDescriptor) -> String { isMissing(value) ? "" : value.stringValue ?? "" }
    private static func number(_ value: NSAppleEventDescriptor) -> Int? { isMissing(value) ? nil : Int(value.int32Value) }

    private static func windowID(_ value: NSAppleEventDescriptor) -> BrowserWindowID? {
        if isMissing(value) { return nil }
        if [Code.text, Code.oldText, Code.utf8].contains(value.descriptorType) { return value.stringValue.map(BrowserWindowID.text) }
        return .number(value.int32Value)
    }

    /// Left, top, right, bottom as a list, or top, left, bottom, right as an old rectangle.
    static func frame(_ value: NSAppleEventDescriptor) -> CGRect? {
        let edges: [CGFloat]
        if value.descriptorType == Code.list, value.numberOfItems == 4 {
            edges = (1...4).map { CGFloat(value.atIndex($0)?.int32Value ?? 0) }
        } else if value.descriptorType == Code.rectangle, value.data.count == 8 {
            let numbers = value.data.withUnsafeBytes { bytes in (0..<4).map { CGFloat(bytes.loadUnaligned(fromByteOffset: $0 * 2, as: Int16.self)) } }
            edges = [numbers[1], numbers[0], numbers[3], numbers[2]]
        } else {
            return nil
        }
        return CGRect(x: edges[0], y: edges[1], width: edges[2] - edges[0], height: edges[3] - edges[1])
    }

    enum Code {
        static let core = code("core"), getData = code("getd"), setData = code("setd")
        static let miscellaneous = code("misc"), activate = code("actv")
        static let direct = code("----"), data = code("data"), errorNumber = code("errn")
        static let object = code("obj "), want = code("want"), form = code("form"), key = code("seld"), container = code("from")
        static let property = code("prop"), byIndex = code("indx"), ordinal = code("abso"), all = code("all ")
        static let list = code("list"), nothing = code("null"), type = code("type"), rectangle = code("qdrt")
        static let text = code("utxt"), oldText = code("TEXT"), utf8 = code("utf8")
        static let window = code("cwin"), id = code("ID  "), name = code("pnam"), index = code("pidx"), bounds = code("pbnd")
        static let safariTab = code("bTab"), safariAddress = code("pURL"), currentTab = code("cTab")
        static let chromiumTab = code("CrTb"), chromiumAddress = code("URL "), activeTabIndex = code("acTI")

        static func code(_ text: String) -> OSType { text.utf8.reduce(0) { $0 << 8 | OSType($1) } }
    }
}
