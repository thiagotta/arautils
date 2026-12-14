/// The red badges of the Dock.
public enum DockBadge {
    /// What fits on a tile's icon.
    public static func short(_ badge: String) -> String {
        if badge.count <= 3 { return badge }
        if isNumber(badge), badge.filter(\.isNumber).count > 3 { return "999+" }
        return badge.count == 4 ? badge : "•"
    }

    public static func spoken(_ badge: String) -> String {
        isNumber(badge) ? "\(badge) new item\(badge == "1" ? "" : "s")" : "Badge \(badge)"
    }

    /// Numbers come with or without separators, depending on the app.
    private static func isNumber(_ badge: String) -> Bool {
        badge.contains(where: \.isNumber) && badge.allSatisfy { $0.isNumber || ",.'’".contains($0) || $0.isWhitespace }
    }

    /// The badge of each tile: an app has only one, so it is on the first of its tiles.
    public static func places(_ badges: [Int32: String], among windows: [WindowSnapshot]) -> [String?] {
        var left = badges
        return windows.map { left.removeValue(forKey: $0.pid) }
    }
}
