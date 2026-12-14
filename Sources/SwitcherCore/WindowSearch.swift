import Foundation

/// A tab of a browser window, as its browser describes it.
public struct BrowserTab: Equatable, Sendable {
    public var pid: Int32
    public var browserName: String
    public var bundleID: String
    /// The browser's own name for the window.
    public var browserWindow: BrowserWindowID
    /// The same window as the switcher knows it, or nil when it could not be told which one it is.
    public var window: WindowID?
    /// The place in the window, starting at 1.
    public var position: Int
    /// The browser's own name for the tab, if it has names for tabs.
    public var identity: String?
    public let title: String
    public let address: String
    public var isActive: Bool
    /// The address as people read it. Some pages keep their whole content in the address, so there
    /// is a limit to what is searched and shown.
    public let displayAddress: String
    public let displayTitle: String
    private static let lengthLimit = 500

    public init(
        pid: Int32, browserName: String, bundleID: String, browserWindow: BrowserWindowID, window: WindowID?,
        position: Int, identity: String? = nil, title: String, address: String, isActive: Bool = false
    ) {
        self.pid = pid
        self.browserName = browserName
        self.bundleID = bundleID
        self.browserWindow = browserWindow
        self.window = window
        self.position = position
        self.identity = identity
        self.title = title
        self.address = address
        self.isActive = isActive
        displayAddress = SearchText.withoutPrefix(String(address.prefix(Self.lengthLimit)))
        let trimmed = title.prefix(Self.lengthLimit).trimmingCharacters(in: .whitespacesAndNewlines)
        displayTitle = trimmed.isEmpty ? (displayAddress.isEmpty ? "Untitled" : displayAddress) : trimmed
    }

    /// Finds a tab again after others were opened, closed or moved: by identity, else at the same
    /// place, else by address and title. Returns its place, starting at 1.
    public func place(amongIdentities identities: [String], addresses: [String], titles: [String]) -> Int? {
        if let identity, !identities.isEmpty { return identities.firstIndex(of: identity).map { $0 + 1 } }
        func matches(_ index: Int) -> Bool { addresses.indices.contains(index) && addresses[index] == address }
        func hasTitle(_ index: Int) -> Bool { titles.indices.contains(index) && titles[index] == title }
        if matches(position - 1), !address.isEmpty || hasTitle(position - 1) { return position }
        let same = addresses.indices.filter(matches)
        if let exact = same.first(where: hasTitle) { return exact + 1 }
        return address.isEmpty ? nil : same.first.map { $0 + 1 }
    }
}

/// Browsers number their windows or give them a text.
public enum BrowserWindowID: Hashable, Sendable {
    case number(Int32)
    case text(String)
}

/// What a search found, in the order it is shown: windows, apps without windows, then tabs.
public struct SearchResults: Equatable, Sendable {
    public struct WindowMatch: Equatable, Sendable {
        public var window: WindowSnapshot
        /// What matched in `displayTitle`.
        public var titleRanges: [Range<String.Index>] = []
        /// What matched in `appName`.
        public var appRanges: [Range<String.Index>] = []
        public init(window: WindowSnapshot, titleRanges: [Range<String.Index>] = [], appRanges: [Range<String.Index>] = []) {
            self.window = window
            self.titleRanges = titleRanges
            self.appRanges = appRanges
        }

        /// The title with what matched in it. Found by the name of the app alone, the name comes
        /// first, or nothing would say why the window is there.
        public var caption: (text: String, ranges: [Range<String.Index>]) {
            guard titleRanges.isEmpty, !appRanges.isEmpty, window.displayTitle != window.appName else { return (window.displayTitle, titleRanges) }
            // The text starts with the name, so the places in the name are places in the text.
            let text = window.appName + " — " + window.displayTitle
            let ranges = appRanges.compactMap { range -> Range<String.Index>? in
                let offsets = NSRange(range, in: window.appName)
                return Range(offsets, in: text)
            }
            return (text, ranges)
        }
    }

    public struct TabMatch: Equatable, Sendable {
        public var tab: BrowserTab
        /// What matched in `displayTitle`.
        public var titleRanges: [Range<String.Index>] = []
        /// What matched in `displayAddress`.
        public var addressRanges: [Range<String.Index>] = []
    }

    /// Apps without windows come after the windows.
    public var windows: [WindowMatch] = []
    public var tabs: [TabMatch] = []
    /// The best of all, or nil when nothing was found or nothing was asked.
    public var best: Int?
    /// Whether there was something to look for.
    public var isFiltered = false

    public init() {}

    public var count: Int { windows.count + tabs.count }

    public func tab(at index: Int) -> BrowserTab? {
        tabs.indices.contains(index - windows.count) ? tabs[index - windows.count].tab : nil
    }

    public func window(at index: Int) -> WindowSnapshot? {
        windows.indices.contains(index) ? windows[index].window : nil
    }

    /// What a result stands for, to find it again in newer results.
    public enum Identity: Hashable, Sendable {
        case window(WindowID)
        case tab(pid: Int32, window: BrowserWindowID, key: String)
    }

    public func identity(at index: Int) -> Identity? {
        if let window = window(at: index) { return .window(window.id) }
        return tab(at: index).map { .tab(pid: $0.pid, window: $0.browserWindow, key: $0.identity ?? "\($0.position) \($0.address)") }
    }

    public func index(of identity: Identity) -> Int? { (0..<count).first { self.identity(at: $0) == identity } }
}

/// Finds windows and browser tabs by what they are called.
///
/// Every word has to be found. Words that start a text or a word rank above those found inside one.
/// There is no letter-by-letter matching: it finds nearly everything, in an order nobody expects.
public enum WindowSearch {
    /// More tabs than anybody reads.
    public static let tabLimit = 50

    /// - Parameters:
    ///   - windows: in their usual order, which decides between equals.
    ///   - apps: apps without windows that are found but not shown before something is typed.
    public static func run(_ query: String, windows: [WindowSnapshot], apps: [WindowSnapshot] = [], tabs: [BrowserTab]) -> SearchResults {
        var results = SearchResults()
        let words = SearchText.words(of: query)
        guard !words.isEmpty else {
            results.windows = windows.map { .init(window: $0) }
            return results
        }
        results.isFiltered = true
        var best: Int?

        var found: [(match: SearchResults.WindowMatch, score: Int)] = []
        for window in windows + apps {
            // The name of an app counts the same whether or not it has windows.
            let fields = window.isApp ? [(window.appName, 2)] : [(window.displayTitle, 3), (window.appName, 2)]
            guard let hit = SearchText.hit(words, in: fields) else { continue }
            found.append((.init(window: window, titleRanges: hit.ranges[0], appRanges: hit.ranges.count > 1 ? hit.ranges[1] : []), hit.score))
        }
        let rankedWindows = ranked(found.filter { !$0.match.window.isApp }, by: \.score)
        let rankedApps = ranked(found.filter(\.match.window.isApp), by: \.score)
        results.windows = (rankedWindows + rankedApps).map(\.match)

        let listed = Set(results.windows.map(\.window.id))
        var foundTabs: [(match: SearchResults.TabMatch, score: Int)] = []
        for tab in tabs {
            // The window itself is in the list already.
            if tab.isActive {
                if let window = tab.window {
                    if listed.contains(window) { continue }
                } else if results.windows.contains(where: { $0.window.pid == tab.pid && BrowserWindowPairing.isTitle(tab.title, of: $0.window.title) }) {
                    continue
                }
            }
            guard let hit = SearchText.hit(words, in: [(tab.displayTitle, 3), (tab.displayAddress, 2)], address: tab.address) else { continue }
            foundTabs.append((.init(tab: tab, titleRanges: hit.ranges[0], addressRanges: hit.ranges[1]), hit.score))
        }
        let rankedTabs = ranked(foundTabs, by: \.score).prefix(tabLimit)
        results.tabs = rankedTabs.map(\.match)

        // The first of each kind is its best; among equals the kind listed first wins.
        let leaders = [(0, rankedWindows.first?.score), (rankedWindows.count, rankedApps.first?.score), (results.windows.count, rankedTabs.first?.score)]
        for case (let index, let score?) in leaders where score > (best ?? 0) { (results.best, best) = (index, score) }
        return results
    }

    private static func ranked<Element>(_ elements: [Element], by score: KeyPath<Element, Int>) -> [Element] {
        elements.enumerated()
            .sorted { ($1.element[keyPath: score], $0.offset) < ($0.element[keyPath: score], $1.offset) }
            .map(\.element)
    }
}

/// Text comparison for searching.
enum SearchText {
    private static let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]

    struct Word: Equatable {
        /// As typed.
        var typed: String
        /// Without what addresses start and end with. Empty while only that has been typed.
        var text: String
    }

    static func words(of query: String) -> [Word] {
        query.split(whereSeparator: \.isWhitespace).map { Word(typed: String($0), text: withoutPrefix(String($0))) }
    }

    /// An address without what every address starts with, and without a slash at the end.
    static func withoutPrefix(_ address: String) -> String {
        var text = Substring(address)
        for prefix in ["https://", "http://"] where text.lowercased().hasPrefix(prefix) {
            text = text.dropFirst(prefix.count)
            break
        }
        if text.lowercased().hasPrefix("www.") { text = text.dropFirst(4) }
        if text.count > 1 || text.count < address.count, text.hasSuffix("/") { text = text.dropLast() }
        return String(text)
    }

    struct Hit {
        var score: Int
        /// What matched in each field.
        var ranges: [[Range<String.Index>]]
    }

    /// Looks for all words in these texts, which carry a weight. Nil unless every word is in one.
    /// - Parameter address: the whole address, so that typing it from its very start finds it at
    ///   every step.
    static func hit(_ words: [Word], in fields: [(text: String, weight: Int)], address: String = "") -> Hit? {
        var total = 0
        var ranges = fields.map { _ in [Range<String.Index>]() }
        for word in words {
            var best = 0
            for (index, field) in fields.enumerated() {
                guard !word.text.isEmpty, let found = place(of: word.text, in: field.text) else { continue }
                best = max(best, found.quality * 10 + field.weight)
                ranges[index] += found.ranges
            }
            if best == 0, startsAddress(word.typed, address) { best = 1 }
            guard best > 0 else { return nil }
            total += best
        }
        return Hit(score: total / words.count, ranges: ranges.map(merged))
    }

    private static func startsAddress(_ word: String, _ address: String) -> Bool {
        guard !address.isEmpty else { return false }
        if address.range(of: word, options: [.caseInsensitive, .anchored]) != nil { return true }
        guard let scheme = address.range(of: "://") else { return false }
        return address.range(of: word, options: [.caseInsensitive, .anchored], range: scheme.upperBound..<address.endIndex) != nil
    }

    /// The best place of a word in a text: all of it, its start, the start of a word, the initials
    /// of successive words, or somewhere inside.
    static func place(of word: String, in text: String) -> (quality: Int, ranges: [Range<String.Index>])? {
        var inside: Range<String.Index>?
        var start = text.startIndex
        while start < text.endIndex, let range = text.range(of: word, options: options, range: start..<text.endIndex) {
            if range.lowerBound == text.startIndex { return (range.upperBound == text.endIndex ? 5 : 4, [range]) }
            if isWordStart(range.lowerBound, in: text) { return (3, [range]) }
            inside = inside ?? range
            start = text.index(after: range.lowerBound)
        }
        if let initials = initials(word, in: text) { return (2, initials) }
        return inside.map { (1, [$0]) }
    }

    private static func isWordStart(_ index: String.Index, in text: String) -> Bool {
        guard index > text.startIndex else { return true }
        let previous = text[text.index(before: index)]
        return !previous.isLetter && !previous.isNumber
    }

    private static func initials(_ word: String, in text: String) -> [Range<String.Index>]? {
        guard word.count > 1, word.allSatisfy(\.isLetter) else { return nil }
        let starts = text.indices.filter { text[$0].isLetter && isWordStart($0, in: text) }
        let letters = Array(word)
        guard starts.count >= letters.count else { return nil }
        for first in 0...(starts.count - letters.count) {
            let candidates = starts[first..<(first + letters.count)]
            let matches = zip(candidates, letters).allSatisfy { index, letter in
                String(text[index]).compare(String(letter), options: options) == .orderedSame
            }
            if matches { return candidates.map { $0..<text.index(after: $0) } }
        }
        return nil
    }

    private static func merged(_ ranges: [Range<String.Index>]) -> [Range<String.Index>] {
        var result: [Range<String.Index>] = []
        for range in ranges.sorted(by: { $0.lowerBound < $1.lowerBound }) {
            if let last = result.last, range.lowerBound <= last.upperBound {
                result[result.count - 1] = last.lowerBound..<max(last.upperBound, range.upperBound)
            } else {
                result.append(range)
            }
        }
        return result
    }
}

/// Pairs a browser's windows with those of the WindowServer when the two use different numbers.
public enum BrowserWindowPairing {
    public struct Described: Equatable, Sendable {
        public var id: BrowserWindowID
        public var frame: CGRect
        /// The title of its active tab.
        public var title: String
        public init(id: BrowserWindowID, frame: CGRect, title: String) {
            self.id = id
            self.frame = frame
            self.title = title
        }
    }

    public struct Listed: Equatable, Sendable {
        public var id: WindowID
        public var frame: CGRect?
        public var title: String
        public init(id: WindowID, frame: CGRect?, title: String) {
            self.id = id
            self.frame = frame
            self.title = title
        }
    }

    /// Windows that agree in frame and title first, then those that alone agree in one of the two.
    public static func pair(_ described: [Described], with listed: [Listed]) -> [BrowserWindowID: WindowID] {
        var pairs: [BrowserWindowID: WindowID] = [:]
        var left = described, free = listed
        // A title can also be the beginning of another one; then the longer one is meant.
        func sameTitle(_ window: Described, _ other: Listed) -> Bool {
            guard isTitle(window.title, of: other.title) else { return false }
            return !left.contains { $0.title.count > window.title.count && isTitle($0.title, of: other.title) }
        }
        func take(where agrees: (Described, Listed) -> Bool) {
            for window in left {
                let candidates = free.filter { agrees(window, $0) }
                let rivals = left.filter { other in candidates.contains { agrees(other, $0) } }
                guard candidates.count == 1, rivals.count == 1 else { continue }
                pairs[window.id] = candidates[0].id
                free.removeAll { $0.id == candidates[0].id }
                left.removeAll { $0.id == window.id }
            }
        }
        take { sameFrame($0.frame, $1.frame) && sameTitle($0, $1) }
        take { sameFrame($0.frame, $1.frame) }
        take { sameTitle($0, $1) }
        return pairs
    }

    private static func sameFrame(_ a: CGRect, _ b: CGRect?) -> Bool {
        guard let b else { return false }
        return abs(a.minX - b.minX) <= 2 && abs(a.minY - b.minY) <= 2 && abs(a.width - b.width) <= 2 && abs(a.height - b.height) <= 2
    }

    /// Browsers add their own name, and more, to the title of the tab.
    static func isTitle(_ tab: String, of window: String) -> Bool {
        !tab.isEmpty && (window == tab || window.hasPrefix(tab + " "))
    }
}
