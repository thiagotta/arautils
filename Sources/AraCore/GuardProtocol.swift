/// What AraUtils tells `arautils-guard`: one line with the numbers of the macOS shortcuts it has
/// switched off right now. Each line replaces the one before.
public enum GuardProtocol {
    /// ⌘⇥ and "move focus to next window", each with its ⇧ variant. Nothing else is ever touched.
    public static let shortcuts: [(forward: Int32, backward: Int32)] = [(1, 2), (27, 220)]
    private static let known = Set(shortcuts.flatMap { [$0.forward, $0.backward] })

    public static func line(_ taken: [Int32]) -> String {
        taken.filter(known.contains).map(String.init).joined(separator: " ") + "\n"
    }

    /// What has to be given back after everything received. An unfinished last line does not count.
    public static func taken(in received: String) -> [Int32] {
        guard let end = received.lastIndex(of: "\n") else { return [] }
        let last = received[..<end].split(separator: "\n", omittingEmptySubsequences: false).last ?? ""
        return last.split(separator: " ").compactMap { Int32($0) }.filter(known.contains)
    }
}
