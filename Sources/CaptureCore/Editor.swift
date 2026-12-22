import CoreGraphics
import Foundation

/// A colour as four bytes' worth of values from 0 to 1.
public struct EditorRGBA: Hashable, Sendable {
    public var red, green, blue, alpha: CGFloat
    public init(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }
}

public enum EditorColor: String, CaseIterable, Sendable {
    case red, yellow, green, blue, black, white

    public var title: String { rawValue.capitalized }

    public var rgba: EditorRGBA {
        switch self {
        case .red: EditorRGBA(1, 0.231, 0.188)
        case .yellow: EditorRGBA(1, 0.8, 0)
        case .green: EditorRGBA(0.204, 0.78, 0.349)
        case .blue: EditorRGBA(0, 0.478, 1)
        case .black: EditorRGBA(0, 0, 0)
        case .white: EditorRGBA(1, 1, 1)
        }
    }
}

public enum EditorSize: Int, CaseIterable, Sendable {
    case thin, medium, thick

    public var title: String {
        switch self {
        case .thin: "Thin"
        case .medium: "Medium"
        case .thick: "Thick"
        }
    }

    /// Lines, in points.
    public var lineWidth: CGFloat { [2, 4, 8][rawValue] }
    /// Text, in points.
    public var fontSize: CGFloat { [16, 24, 36][rawValue] }
    /// The highlighter's band, in points.
    public var highlighterWidth: CGFloat { [12, 20, 32][rawValue] }
    /// A step's disc, in points.
    public var stepDiameter: CGFloat { [22, 30, 42][rawValue] }
}

public enum EditorTool: String, CaseIterable, Sendable {
    case select, crop, pen, highlighter, arrow, box, oval, text, step, spotlight, cover, pixelate

    public var title: String {
        switch self {
        case .select: "Select"
        case .pen: "Pen"
        case .highlighter: "Highlighter"
        case .crop: "Crop"
        case .arrow: "Arrow"
        case .box: "Box"
        case .oval: "Oval"
        case .text: "Text"
        case .step: "Step"
        case .spotlight: "Spotlight"
        case .cover: "Cover"
        case .pixelate: "Pixelate"
        }
    }

    /// The key that chooses it.
    public var key: Character {
        switch self {
        case .select: "v"
        case .crop: "c"
        case .pen: "p"
        case .highlighter: "h"
        case .arrow: "a"
        case .box: "r"
        case .oval: "o"
        case .text: "t"
        case .step: "n"
        case .spotlight: "s"
        case .cover: "b"
        case .pixelate: "x"
        }
    }

    public var help: String { "\(title) (\(key.uppercased()))" }
}

public enum MarkKind: Equatable, Sendable {
    /// Where the pointer went.
    case pen([CGPoint], color: EditorColor, size: EditorSize)
    case arrow(from: CGPoint, to: CGPoint, color: EditorColor, size: EditorSize)
    case box(CGRect, color: EditorColor, size: EditorSize)
    case text(String, at: CGPoint, color: EditorColor, size: EditorSize)
    /// Filled with the colour around it.
    case cover(CGRect, fill: EditorRGBA)
    /// A wide translucent band where the pointer went.
    case highlighter([CGPoint], color: EditorColor, size: EditorSize)
    /// The ellipse inside the rectangle.
    case oval(CGRect, color: EditorColor, size: EditorSize)
    /// A numbered disc centred on the point.
    case step(Int, at: CGPoint, color: EditorColor, size: EditorSize)
    /// Stays bright; the rest of the capture is dimmed.
    case spotlight(CGRect)
    /// Blocks of the average colour under them.
    case pixelate(CGRect)

    /// Kept on the capture: these hide or dim what is there, and there is nothing outside it.
    public var staysOnCapture: Bool {
        switch self {
        case .cover, .spotlight, .pixelate: true
        default: false
        }
    }

    func moved(by delta: CGVector) -> MarkKind {
        switch self {
        case .pen(let points, let color, let size): .pen(points.map { $0 + delta }, color: color, size: size)
        case .highlighter(let points, let color, let size): .highlighter(points.map { $0 + delta }, color: color, size: size)
        case .oval(let rect, let color, let size): .oval(rect.offsetBy(dx: delta.dx, dy: delta.dy), color: color, size: size)
        case .step(let number, let at, let color, let size): .step(number, at: at + delta, color: color, size: size)
        case .spotlight(let rect): .spotlight(rect.offsetBy(dx: delta.dx, dy: delta.dy))
        case .pixelate(let rect): .pixelate(rect.offsetBy(dx: delta.dx, dy: delta.dy))
        case .arrow(let from, let to, let color, let size):
            .arrow(from: from + delta, to: to + delta, color: color, size: size)
        case .box(let rect, let color, let size): .box(rect.offsetBy(dx: delta.dx, dy: delta.dy), color: color, size: size)
        case .text(let text, let at, let color, let size): .text(text, at: at + delta, color: color, size: size)
        case .cover(let rect, let fill): .cover(rect.offsetBy(dx: delta.dx, dy: delta.dy), fill: fill)
        }
    }

    func styled(_ color: EditorColor?, _ size: EditorSize?) -> MarkKind {
        switch self {
        case .pen(let points, let old, let oldSize): .pen(points, color: color ?? old, size: size ?? oldSize)
        case .arrow(let from, let to, let old, let oldSize): .arrow(from: from, to: to, color: color ?? old, size: size ?? oldSize)
        case .box(let rect, let old, let oldSize): .box(rect, color: color ?? old, size: size ?? oldSize)
        case .text(let text, let at, let old, let oldSize): .text(text, at: at, color: color ?? old, size: size ?? oldSize)
        case .highlighter(let points, let old, let oldSize): .highlighter(points, color: color ?? old, size: size ?? oldSize)
        case .oval(let rect, let old, let oldSize): .oval(rect, color: color ?? old, size: size ?? oldSize)
        case .step(let number, let at, let old, let oldSize): .step(number, at: at, color: color ?? old, size: size ?? oldSize)
        case .cover, .spotlight, .pixelate: self
        }
    }
}

public struct Mark: Equatable, Sendable {
    public let id: Int
    public var kind: MarkKind
    public init(id: Int, kind: MarkKind) {
        self.id = id
        self.kind = kind
    }
}

/// What is drawn on a capture, in points from its top left.
public struct EditorDocument: Equatable, Sendable {
    /// The capture's size in points.
    public let size: CGSize
    /// What is kept of it.
    public var crop: CGRect
    public var marks: [Mark]

    public init(size: CGSize) {
        self.size = size
        crop = CGRect(origin: .zero, size: size)
        marks = []
    }
}

/// Measures text as it will be drawn.
public typealias TextMeasure = @Sendable (String, CGFloat) -> CGSize

/// Turns pointer and keys into changes of the document, and keeps them for undoing.
public struct Editor {
    public enum Draft: Equatable, Sendable {
        case mark(MarkKind)
        case crop(CGRect)
    }

    /// Asks the window for a text field.
    public struct TextRequest: Equatable, Sendable {
        public let at: CGPoint
        public let text: String
        public let color: EditorColor
        public let size: EditorSize
        /// The mark it replaces when done.
        public let editing: Int?
    }

    public static let minimumDrag: CGFloat = 4

    public private(set) var document: EditorDocument
    /// The pen at first: most marks circle or underline something.
    public private(set) var tool: EditorTool = .pen
    public private(set) var color: EditorColor = .red
    public private(set) var size: EditorSize = .medium
    public private(set) var selection: Int?
    public private(set) var draft: Draft?
    public private(set) var typing: TextRequest?
    /// Whether the document is as it was when last copied or saved, or opened.
    public var isUnchanged: Bool { document == delivered }
    /// Where the pointer counts, in the capture's points: the window's room. Points beyond are held at
    /// its edge. Marks reaching past the frame grow it up to here. None: no limit.
    public var limit: CGRect?

    private let original: EditorDocument
    private var delivered: EditorDocument
    private var past: [EditorDocument] = []
    private var future: [EditorDocument] = []
    private var nextID = 1
    private var start: CGPoint?
    /// The pen's path so far.
    private var path: [CGPoint] = []
    private var moving: (id: Int, from: CGPoint, before: EditorDocument)?
    private let measure: TextMeasure
    private let fill: (CGRect) -> EditorRGBA

    public init(size: CGSize, measure: @escaping TextMeasure, fill: @escaping (CGRect) -> EditorRGBA) {
        document = EditorDocument(size: size)
        original = document
        delivered = document
        self.measure = measure
        self.fill = fill
    }

    public var canUndo: Bool { !past.isEmpty }
    public var canRedo: Bool { !future.isEmpty }

    // MARK: Choices

    public mutating func choose(_ tool: EditorTool) {
        self.tool = tool
        draft = nil
        if tool != .select { selection = nil }
    }

    /// Also restyles the selected mark.
    public mutating func choose(_ color: EditorColor) {
        self.color = color
        restyle(color, nil)
    }

    public mutating func choose(_ size: EditorSize) {
        self.size = size
        restyle(nil, size)
    }

    private mutating func restyle(_ color: EditorColor?, _ size: EditorSize?) {
        guard let selection, let index = document.marks.firstIndex(where: { $0.id == selection }) else { return }
        let styled = document.marks[index].kind.styled(color, size)
        guard styled != document.marks[index].kind else { return }
        let crop = grown(document.crop, by: styled)
        change {
            $0.marks[index].kind = styled
            $0.crop = crop
        }
    }

    // MARK: Pointer

    /// Points are on the whole capture, not the crop.
    public mutating func pointerDown(at point: CGPoint, clickCount: Int = 1) {
        let point = held(point)
        draft = nil
        start = point
        switch tool {
        case .select:
            guard let id = hit(point) else {
                selection = nil
                return
            }
            selection = id
            if clickCount >= 2, let mark = document.marks.first(where: { $0.id == id }), case .text(let text, let at, let color, let size) = mark.kind {
                typing = TextRequest(at: at, text: text, color: color, size: size, editing: id)
                start = nil
                return
            }
            moving = (id, point, document)
        case .text:
            typing = TextRequest(at: point, text: "", color: color, size: size, editing: nil)
            start = nil
        case .pen, .highlighter:
            selection = nil
            path = [point]
        case .step:
            selection = nil
            draft = .mark(.step(nextStep, at: point, color: color, size: size))
        case .crop, .arrow, .box, .oval, .cover, .spotlight, .pixelate:
            selection = nil
        }
    }

    /// With `constrained` (Shift held), arrows keep to 45° steps and boxes and covers are square.
    public mutating func pointerDragged(to point: CGPoint, constrained: Bool = false) {
        let point = held(point)
        guard let start else { return }
        if let moving {
            let delta = CGVector(dx: point.x - moving.from.x, dy: point.y - moving.from.y)
            var document = moving.before
            if let index = document.marks.firstIndex(where: { $0.id == moving.id }) {
                document.marks[index].kind = document.marks[index].kind.moved(by: delta)
            }
            self.document = document
            return
        }
        switch tool {
        case .pen, .highlighter:
            if let last = path.last, hypot(point.x - last.x, point.y - last.y) >= 0.5 { path.append(point) }
            let points = constrained ? [start, point] : path
            draft = .mark(tool == .pen ? .pen(points, color: color, size: size) : .highlighter(points, color: color, size: size))
        case .step:
            draft = .mark(.step(nextStep, at: point, color: color, size: size))
        case .oval:
            draft = .mark(.oval(Self.rect(start, point, square: constrained), color: color, size: size))
        case .spotlight:
            draft = .mark(.spotlight(Self.rect(start, point, square: constrained)))
        case .pixelate:
            draft = .mark(.pixelate(Self.rect(start, point, square: constrained)))
        case .arrow:
            let end = constrained ? Self.snapped(point, from: start) : point
            draft = .mark(.arrow(from: start, to: end, color: color, size: size))
        case .box:
            draft = .mark(.box(Self.rect(start, point, square: constrained), color: color, size: size))
        case .cover:
            draft = .mark(.cover(Self.rect(start, point, square: constrained), fill: EditorRGBA(0.5, 0.5, 0.5)))
        case .crop:
            draft = .crop(Self.rect(start, point, square: constrained).intersection(document.crop))
        case .select, .text:
            break
        }
    }

    public mutating func pointerUp(at point: CGPoint, constrained: Bool = false) {
        defer {
            start = nil
            draft = nil
            moving = nil
            path = []
        }
        if let moving {
            pointerDragged(to: point)
            var moved = document
            if let index = moved.marks.firstIndex(where: { $0.id == moving.id }) { moved.crop = grown(moved.crop, by: moved.marks[index].kind) }
            document = moving.before
            if moved != document { change { $0 = moved } }
            return
        }
        guard start != nil else { return }
        pointerDragged(to: point, constrained: constrained)
        guard let draft else { return }
        switch draft {
        case .crop(let rect):
            guard rect.width >= Self.minimumDrag, rect.height >= Self.minimumDrag else { return }
            change { $0.crop = rect }
        case .mark(let kind):
            guard let kind = finished(kind) else { return }
            add(kind)
        }
    }

    /// Drops what is being drawn, typed or moved. Returns whether there was anything.
    public mutating func cancel() -> Bool {
        if let moving {
            document = moving.before
            self.moving = nil
            start = nil
            return true
        }
        if draft != nil || typing != nil {
            draft = nil
            typing = nil
            start = nil
            return true
        }
        if selection != nil {
            selection = nil
            return true
        }
        return false
    }

    // MARK: Text

    /// The text field is done. Empty text adds nothing, or removes the text being edited.
    public mutating func finishTyping(_ text: String) {
        guard let request = typing else { return }
        typing = nil
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let id = request.editing, let index = document.marks.firstIndex(where: { $0.id == id }) {
            if trimmed.isEmpty {
                change { $0.marks.remove(at: index) }
                selection = nil
            } else if case .text(let old, _, _, _) = document.marks[index].kind, old != text {
                let kind = MarkKind.text(text, at: request.at, color: request.color, size: request.size)
                let crop = grown(document.crop, by: kind)
                change {
                    $0.marks[index].kind = kind
                    $0.crop = crop
                }
            }
            return
        }
        guard !trimmed.isEmpty else { return }
        add(.text(text, at: request.at, color: request.color, size: request.size))
    }

    // MARK: Editing

    public mutating func deleteSelection() {
        guard let selection, let index = document.marks.firstIndex(where: { $0.id == selection }) else { return }
        change { $0.marks.remove(at: index) }
        self.selection = nil
    }

    public mutating func undo() {
        guard let last = past.popLast() else { return }
        future.append(document)
        document = last
        dropMissingSelection()
    }

    public mutating func redo() {
        guard let next = future.popLast() else { return }
        past.append(document)
        document = next
        dropMissingSelection()
    }

    /// The document as it is now was copied or saved.
    public mutating func delivered(_ document: EditorDocument) { delivered = document }

    // MARK: Looking

    /// The topmost mark under the point.
    /// Marks drawn over covers, spotlights and pixelated areas come first, so that they can be picked.
    public func hit(_ point: CGPoint) -> Int? {
        func under(_ mark: Mark) -> Bool { bounds(of: mark.kind).insetBy(dx: -4, dy: -4).contains(point) && touches(mark.kind, point) }
        return (document.marks.last { !$0.kind.staysOnCapture && under($0) } ?? document.marks.last { $0.kind.staysOnCapture && under($0) })?.id
    }

    /// The number the next step takes: one more than the highest there.
    public var nextStep: Int {
        document.marks.reduce(0) { highest, mark in
            if case .step(let number, _, _, _) = mark.kind { return max(highest, number) }
            return highest
        } + 1
    }

    /// Where a mark lies, for selecting and outlining it.
    public func bounds(of kind: MarkKind) -> CGRect {
        switch kind {
        case .pen(let points, _, let size):
            let xs = points.map(\.x), ys = points.map(\.y)
            guard let left = xs.min(), let right = xs.max(), let top = ys.min(), let bottom = ys.max() else { return .null }
            return CGRect(x: left, y: top, width: right - left, height: bottom - top).insetBy(dx: -size.lineWidth / 2, dy: -size.lineWidth / 2)
        case .arrow(let from, let to, _, let size):
            let pad = Self.headLength(size) / 2
            return CGRect(x: min(from.x, to.x), y: min(from.y, to.y), width: abs(to.x - from.x), height: abs(to.y - from.y)).insetBy(dx: -pad, dy: -pad)
        case .box(let rect, _, let size), .oval(let rect, _, let size): return rect.insetBy(dx: -size.lineWidth / 2, dy: -size.lineWidth / 2)
        case .text(let text, let at, _, let size): return CGRect(origin: at, size: measure(text, size.fontSize))
        case .cover(let rect, _), .spotlight(let rect), .pixelate(let rect): return rect
        case .highlighter(let points, _, let size):
            let xs = points.map(\.x), ys = points.map(\.y)
            guard let left = xs.min(), let right = xs.max(), let top = ys.min(), let bottom = ys.max() else { return .null }
            return CGRect(x: left, y: top, width: right - left, height: bottom - top).insetBy(dx: -size.highlighterWidth / 2, dy: -size.highlighterWidth / 2)
        case .step(_, let at, _, let size):
            let radius = size.stepDiameter / 2
            return CGRect(x: at.x - radius, y: at.y - radius, width: radius * 2, height: radius * 2)
        }
    }

    public static func headLength(_ size: EditorSize) -> CGFloat { max(10, size.lineWidth * 4) }

    // MARK: Private

    private func touches(_ kind: MarkKind, _ point: CGPoint) -> Bool {
        switch kind {
        case .pen(let points, _, let size):
            return Self.near(point, points, size.lineWidth / 2 + 4)
        case .highlighter(let points, _, let size):
            return Self.near(point, points, size.highlighterWidth / 2 + 2)
        case .oval(let rect, _, let size):
            // Near the outline: inside the ellipse grown by the reach, outside the one shrunk by it.
            let reach = size.lineWidth / 2 + 4
            func inside(_ grow: CGFloat) -> Bool {
                let a = rect.width / 2 + grow, b = rect.height / 2 + grow
                guard a > 0, b > 0 else { return false }
                let x = (point.x - rect.midX) / a, y = (point.y - rect.midY) / b
                return x * x + y * y <= 1
            }
            return inside(reach) && !inside(-reach)
        case .step(_, let at, _, let size):
            return hypot(point.x - at.x, point.y - at.y) <= size.stepDiameter / 2 + 2
        case .arrow(let from, let to, _, let size):
            return Self.distance(point, from, to) <= max(size.lineWidth, Self.headLength(size) / 2) + 4
        case .box(let rect, _, let size):
            let outer = rect.insetBy(dx: -size.lineWidth / 2 - 4, dy: -size.lineWidth / 2 - 4)
            let inner = rect.insetBy(dx: size.lineWidth / 2 + 4, dy: size.lineWidth / 2 + 4)
            return outer.contains(point) && (inner.isNull || inner.isEmpty || !inner.contains(point))
        case .text, .cover, .spotlight, .pixelate:
            return true
        }
    }

    private func finished(_ kind: MarkKind) -> MarkKind? {
        switch kind {
        case .pen(let points, _, _), .highlighter(let points, _, _):
            let length = zip(points, points.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
            return length >= Self.minimumDrag ? kind : nil
        case .oval(let rect, _, _):
            return rect.width >= Self.minimumDrag && rect.height >= Self.minimumDrag ? kind : nil
        case .spotlight(let rect):
            return onCapture(rect).map { .spotlight($0) }
        case .pixelate(let rect):
            return onCapture(rect).map { .pixelate($0) }
        case .step:
            return kind
        case .arrow(let from, let to, _, _):
            return hypot(to.x - from.x, to.y - from.y) >= Self.minimumDrag ? kind : nil
        case .box(let rect, _, _):
            return rect.width >= Self.minimumDrag && rect.height >= Self.minimumDrag ? kind : nil
        case .cover(let rect, _):
            return onCapture(rect).map { .cover($0, fill: fill($0)) }
        case .text:
            return kind
        }
    }

    /// The part of the rectangle on the capture and in the frame, if large enough: only the capture has
    /// anything to hide or dim.
    private func onCapture(_ rect: CGRect) -> CGRect? {
        let rect = rect.intersection(CGRect(origin: .zero, size: document.size)).intersection(document.crop)
        return !rect.isNull && rect.width >= Self.minimumDrag && rect.height >= Self.minimumDrag ? rect : nil
    }

    private mutating func add(_ kind: MarkKind) {
        let id = nextID
        nextID += 1
        let crop = grown(document.crop, by: kind)
        change {
            $0.marks.append(Mark(id: id, kind: kind))
            $0.crop = crop
        }
        selection = id
    }

    /// The frame taken out to hold a mark that reaches past it, no further than the limit.
    /// Covers, spotlights and pixelated areas never grow it.
    func grown(_ crop: CGRect, by kind: MarkKind) -> CGRect {
        if kind.staysOnCapture { return crop }
        var reach = bounds(of: kind).integral
        if let limit { reach = reach.intersection(limit.union(crop)) }
        guard !reach.isNull, !crop.contains(reach) else { return crop }
        return crop.union(reach)
    }

    private func held(_ point: CGPoint) -> CGPoint {
        guard let limit else { return point }
        return CGPoint(x: min(max(point.x, limit.minX), limit.maxX), y: min(max(point.y, limit.minY), limit.maxY))
    }

    private mutating func change(_ body: (inout EditorDocument) -> Void) {
        past.append(document)
        future = []
        body(&document)
    }

    private mutating func dropMissingSelection() {
        if let selection, !document.marks.contains(where: { $0.id == selection }) { self.selection = nil }
    }

    static func rect(_ a: CGPoint, _ b: CGPoint, square: Bool) -> CGRect {
        var width = b.x - a.x, height = b.y - a.y
        if square {
            let side = max(abs(width), abs(height))
            width = width < 0 ? -side : side
            height = height < 0 ? -side : side
        }
        return CGRect(x: min(a.x, a.x + width), y: min(a.y, a.y + height), width: abs(width), height: abs(height))
    }

    static func snapped(_ point: CGPoint, from start: CGPoint) -> CGPoint {
        let dx = point.x - start.x, dy = point.y - start.y
        let length = hypot(dx, dy)
        let step = CGFloat.pi / 4
        let angle = (atan2(dy, dx) / step).rounded() * step
        return CGPoint(x: start.x + (cos(angle) * length).rounded(), y: start.y + (sin(angle) * length).rounded())
    }

    /// Whether the point is within `reach` of the path.
    static func near(_ point: CGPoint, _ points: [CGPoint], _ reach: CGFloat) -> Bool {
        guard let first = points.first else { return false }
        if points.count == 1 { return hypot(point.x - first.x, point.y - first.y) <= reach }
        return zip(points, points.dropFirst()).contains { distance(point, $0, $1) <= reach }
    }

    static func distance(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = b.x - a.x, dy = b.y - a.y
        let lengthSquared = dx * dx + dy * dy
        guard lengthSquared > 0 else { return hypot(p.x - a.x, p.y - a.y) }
        let t = max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / lengthSquared))
        return hypot(p.x - (a.x + t * dx), p.y - (a.y + t * dy))
    }
}

private func + (point: CGPoint, delta: CGVector) -> CGPoint { CGPoint(x: point.x + delta.dx, y: point.y + delta.dy) }

/// The colour a cover takes: the most common along its edge.
public enum CoverColor {
    /// Colours as RGBA bytes. Quantised to 4 bits a channel, so that anti-aliasing does not split a
    /// colour; the answer is the average of the winning group. Grey when there are none.
    public static func mostCommon(_ pixels: [(UInt8, UInt8, UInt8)]) -> EditorRGBA {
        guard !pixels.isEmpty else { return EditorRGBA(0.5, 0.5, 0.5) }
        var groups: [Int: (count: Int, r: Int, g: Int, b: Int)] = [:]
        for (r, g, b) in pixels {
            let key = Int(r >> 4) << 8 | Int(g >> 4) << 4 | Int(b >> 4)
            var group = groups[key] ?? (0, 0, 0, 0)
            group.count += 1
            group.r += Int(r)
            group.g += Int(g)
            group.b += Int(b)
            groups[key] = group
        }
        // Ties go to the lighter colour, so that equal parts of text and page give the page.
        let best = groups.values.max { ($0.count, $0.r + $0.g + $0.b) < ($1.count, $1.r + $1.g + $1.b) }!
        let count = CGFloat(best.count) * 255
        return EditorRGBA(CGFloat(best.r) / count, CGFloat(best.g) / count, CGFloat(best.b) / count)
    }
}
