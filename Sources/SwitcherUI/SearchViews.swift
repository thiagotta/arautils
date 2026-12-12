import AppKit
import AraDesign
import SwitcherCore

/// Text in which what was looked for stands out.
@MainActor
enum Highlight {
    /// What matched is bold; the rest steps back. Without matches the text stays as it is.
    static func text(
        _ string: String, _ ranges: [Range<String.Index>], font: NSFont, color: NSColor = .labelColor
    ) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        let text = NSMutableAttributedString(string: string, attributes: [
            .font: font, .foregroundColor: ranges.isEmpty ? color : .secondaryLabelColor, .paragraphStyle: paragraph,
        ])
        for range in ranges {
            text.addAttributes(
                [.font: NSFont.systemFont(ofSize: font.pointSize, weight: .bold), .foregroundColor: NSColor.labelColor],
                range: NSRange(range, in: string)
            )
        }
        return text
    }

    /// The same, but when the first match would be cut off at this width, the text starts shortly
    /// before it.
    static func text(
        _ string: String, _ ranges: [Range<String.Index>], font: NSFont, color: NSColor = .labelColor, width: CGFloat
    ) -> NSAttributedString {
        let whole = text(string, ranges, font: font, color: color)
        guard let first = ranges.first, width > 0, whole.size().width > width else { return whole }
        let ellipsis = NSAttributedString(string: "…", attributes: whole.attributes(at: 0, effectiveRange: nil))
        let upToMatch = whole.attributedSubstring(from: NSRange(string.startIndex..<first.upperBound, in: string))
        guard upToMatch.size().width + ellipsis.size().width > width else { return whole }
        // One word of context, if it is a short one.
        let before = string[..<first.lowerBound]
        let start = before.dropLast().lastIndex(where: \.isWhitespace).map { string.index(after: $0) }
            .flatMap { string.distance(from: $0, to: first.lowerBound) <= 8 ? $0 : nil } ?? first.lowerBound
        let result = NSMutableAttributedString(attributedString: ellipsis)
        result.append(whole.attributedSubstring(from: NSRange(start..<string.endIndex, in: string)))
        return result
    }
}

/// The search field: a magnifier and the text, in a rounded box.
@MainActor
final class SearchFieldView: NSView, NSTextFieldDelegate {
    /// Keys that are not for the text.
    enum Command { case up, down, next, previous, confirm, cancel }

    let field = NSTextField()
    private let symbol = NSImageView()
    var onChange: ((String) -> Void)?
    var onCommand: ((Command) -> Void)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = Tokens.Radius.tile
        layer?.cornerCurve = .continuous
        symbol.image = NSImage(systemSymbolName: "magnifyingglass", accessibilityDescription: nil)
        symbol.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 15, weight: .medium)
        symbol.contentTintColor = .secondaryLabelColor
        symbol.imageScaling = .scaleNone
        symbol.setAccessibilityElement(false)
        addSubview(symbol)
        field.font = Tokens.Typeface.search
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.cell?.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.delegate = self
        addSubview(field)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func prepare(includesTabs: Bool) {
        field.stringValue = ""
        field.placeholderString = includesTabs ? "Search windows and tabs" : "Search windows"
        field.setAccessibilityLabel(field.placeholderString)
    }

    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() { layer?.backgroundColor = Tokens.Color.fieldFill.cgColor }

    override func layout() {
        super.layout()
        symbol.frame = NSRect(x: Tokens.Space.sm, y: 0, width: 24, height: bounds.height)
        let height = ceil(field.intrinsicContentSize.height)
        let x = symbol.frame.maxX + Tokens.Space.xs
        field.frame = NSRect(x: x, y: ((bounds.height - height) / 2).rounded(), width: bounds.width - x - Tokens.Space.md, height: height)
    }

    /// The box around the text belongs to the field.
    override func mouseDown(with event: NSEvent) {
        if field.currentEditor() == nil { window?.makeFirstResponder(field) }
    }

    func controlTextDidChange(_ notification: Notification) { onChange?(field.stringValue) }

    /// Comes after the input method had the key, so choosing among its candidates still works.
    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        let command: Command
        switch selector {
        case #selector(moveUp(_:)), #selector(moveToBeginningOfDocument(_:)), #selector(moveToBeginningOfParagraph(_:)): command = .up
        case #selector(moveDown(_:)), #selector(moveToEndOfDocument(_:)), #selector(moveToEndOfParagraph(_:)): command = .down
        case #selector(insertTab(_:)), #selector(insertTabIgnoringFieldEditor(_:)): command = .next
        case #selector(insertBacktab(_:)): command = .previous
        case #selector(insertNewline(_:)), #selector(insertNewlineIgnoringFieldEditor(_:)), #selector(insertLineBreak(_:)): command = .confirm
        case #selector(cancelOperation(_:)), #selector(complete(_:)): command = .cancel
        default: return false
        }
        onCommand?(command)
        return true
    }
}

/// One browser tab among the results: icon, title, address.
@MainActor
final class TabRowView: NSView {
    private let icon = NSImageView()
    let title = NSTextField(labelWithString: "")
    let address = NSTextField(labelWithString: "")
    var onPress: (() -> Void)?
    private var match: SearchResults.TabMatch?

    var isSelected = false {
        didSet { if isSelected != oldValue { needsDisplay = true } }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = Tokens.Radius.tile
        icon.imageScaling = .scaleProportionallyUpOrDown
        addSubview(icon)
        for label in [title, address] {
            label.lineBreakMode = .byTruncatingTail
            label.maximumNumberOfLines = 1
            label.cell?.usesSingleLineMode = true
            addSubview(label)
        }
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var isFlipped: Bool { true }
    override var wantsUpdateLayer: Bool { true }

    override func accessibilityPerformPress() -> Bool {
        guard let onPress else { return false }
        onPress()
        return true
    }

    func configure(_ match: SearchResults.TabMatch, icon image: NSImage?, position: Int, total: Int) {
        let tab = match.tab
        self.match = match
        icon.image = image
        toolTip = [tab.displayTitle, tab.displayAddress].filter { !$0.isEmpty }.joined(separator: "\n")
        setAccessibilityLabel(SelectionAnnouncement.text(for: tab, position: position, total: total))
        needsLayout = true
    }

    /// Titles and addresses are not kept in views nobody sees.
    func clear() {
        match = nil
        title.stringValue = ""
        address.stringValue = ""
        toolTip = nil
        setAccessibilityLabel(nil)
        onPress = nil
        isSelected = false
    }

    override func layout() {
        super.layout()
        let side: CGFloat = 24
        icon.frame = NSRect(x: Tokens.Space.sm, y: (bounds.height - side) / 2, width: side, height: side)
        let x = icon.frame.maxX + Tokens.Space.sm
        let width = max(0, bounds.width - x - Tokens.Space.sm)
        if let match {
            // A label keeps a little room for itself on both sides.
            title.attributedStringValue = Highlight.text(
                match.tab.displayTitle, match.titleRanges, font: Tokens.Typeface.tileTitle, width: width - 4
            )
            address.attributedStringValue = Highlight.text(
                match.tab.displayAddress, match.addressRanges, font: Tokens.Typeface.caption, color: .secondaryLabelColor, width: width - 4
            )
            // A tab without a title goes by its address already.
            address.isHidden = match.tab.displayAddress.isEmpty || match.tab.displayAddress == match.tab.displayTitle
        }
        let titleHeight = ceil(title.intrinsicContentSize.height)
        let addressHeight = address.isHidden ? 0 : ceil(address.intrinsicContentSize.height) + 1
        let top = ((bounds.height - titleHeight - addressHeight) / 2).rounded()
        title.frame = NSRect(x: x, y: top, width: width, height: titleHeight)
        address.frame = NSRect(x: x, y: top + titleHeight + 1, width: width, height: max(0, addressHeight - 1))
    }

    override func updateLayer() {
        guard let layer else { return }
        withoutAnimation {
            layer.backgroundColor = isSelected ? Tokens.Color.selectionFill.cgColor : NSColor.clear.cgColor
            layer.borderColor = Tokens.Color.selectionRing.cgColor
            layer.borderWidth = isSelected ? Tokens.selectionRingWidth : 0
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
}

/// Says whose tabs are missing from the results, with a button to change that.
@MainActor
final class SearchNoteView: NSView {
    private let label = NSTextField(labelWithString: "")
    private let button = NSButton(title: "Allow…", target: nil, action: nil)
    var onAllow: (() -> Void)?

    var browsers: [String] = [] {
        didSet {
            label.stringValue = Self.text(for: browsers)
            isHidden = browsers.isEmpty
            needsLayout = true
        }
    }

    static func text(for browsers: [String]) -> String {
        browsers.isEmpty ? "" : "Tabs in \(browsers.formatted(.list(type: .and).locale(Locale(identifier: "en_US")))) are not included."
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        label.font = Tokens.Typeface.caption
        label.textColor = .secondaryLabelColor
        label.lineBreakMode = .byTruncatingTail
        button.controlSize = .small
        button.bezelStyle = .push
        button.font = Tokens.Typeface.caption
        button.refusesFirstResponder = true
        button.target = self
        button.action = #selector(allow)
        addSubview(label)
        addSubview(button)
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    @objc private func allow() { onAllow?() }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func layout() {
        super.layout()
        let size = button.fittingSize, text = label.fittingSize
        let width = min(ceil(text.width) + 4, bounds.width - 2 * Tokens.Space.sm - size.width - Tokens.Space.sm)
        label.frame = NSRect(x: Tokens.Space.sm, y: ((bounds.height - text.height) / 2).rounded(), width: width, height: ceil(text.height))
        button.frame = NSRect(x: label.frame.maxX + Tokens.Space.sm, y: ((bounds.height - size.height) / 2).rounded(), width: size.width, height: size.height)
    }
}
