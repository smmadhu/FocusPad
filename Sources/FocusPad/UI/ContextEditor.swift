import AppKit
import FocusPadKit
import SwiftUI

/// The Context editor: a plain-text NSTextView with Markdown-ish styling, auto-continued and
/// nestable lists (Tab / Shift-Tab), shorthand conversion, and clickable rounded checkboxes.
struct ContextEditor: NSViewRepresentable {
    let text: String
    let placeholder: String
    let bridge: EditorBridge
    let onChange: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = ContextScrollView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay
        scrollView.horizontalScrollElasticity = .none
        scrollView.verticalScrollElasticity = .allowed
        scrollView.borderType = .noBorder

        // Custom layout manager so list markers can be drawn as real controls while the
        // text stays plain Markdown-ish characters ("• ", "1a. ", "☐ ", "☑ ").
        let storage = NSTextStorage()
        let layoutManager = MarkerLayoutManager()
        layoutManager.allowsNonContiguousLayout = false
        storage.addLayoutManager(layoutManager)
        let container = NSTextContainer(size: NSSize(width: 320, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        container.lineFragmentPadding = 0
        layoutManager.addTextContainer(container)

        let textView = FocusTextView(frame: NSRect(x: 0, y: 0, width: 320, height: 120), textContainer: container)
        textView.configure()
        textView.delegate = context.coordinator
        textView.string = text
        textView.applyStyling()
        scrollView.documentView = textView
        context.coordinator.textView = textView
        context.coordinator.styledText = text
        context.coordinator.install(bridge: bridge)
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.install(bridge: bridge)
        guard let textView = scrollView.documentView as? FocusTextView else { return }
        if textView.string != text {
            textView.string = text
            textView.applyStyling()
            context.coordinator.styledText = text
        }
    }

    static func dismantleNSView(_ scrollView: NSScrollView, coordinator: Coordinator) {
        coordinator.textView = nil
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: ContextEditor
        weak var textView: FocusTextView?
        var styledText: String?

        init(_ parent: ContextEditor) {
            self.parent = parent
        }

        func install(bridge: EditorBridge) {
            bridge.toggleLine = { [weak self] prefix in self?.textView?.performLine(prefix) }
            bridge.cycleHeading = { [weak self] in
                self?.textView?.edit { text, selection in
                    MarkdownText.cycleHeading(in: text, selection: selection)
                }
            }
            bridge.toggleInline = { [weak self] marker in
                self?.textView?.edit { text, selection in
                    MarkdownText.toggleInline(marker, in: text, selection: selection)
                }
            }
        }

        func textDidChange(_ notification: Notification) {
            guard let textView else { return }
            parent.onChange(textView.string)
            textView.applyStyling()
            styledText = textView.string
        }
    }
}

/// Keeps the document exactly as wide as the visible clip area (so text wraps at the panel's
/// content width, never wider) and at least as tall, so clicks in empty space land in the text.
final class ContextScrollView: NSScrollView {
    override func layout() {
        super.layout()
        guard let textView = documentView as? NSTextView,
              let container = textView.textContainer,
              let layoutManager = textView.layoutManager
        else { return }
        let width = contentView.bounds.width
        guard width > 0 else { return }
        if abs(textView.frame.width - width) > 0.5 {
            var frame = textView.frame
            frame.size.width = width
            textView.frame = frame
        }
        layoutManager.ensureLayout(for: container)
        let usedHeight = layoutManager.usedRect(for: container).height + textView.textContainerInset.height * 2
        let height = max(contentView.bounds.height, ceil(usedHeight) + 2)
        if abs(textView.frame.height - height) > 0.5 {
            var frame = textView.frame
            frame.size.height = height
            textView.frame = frame
        }
    }
}

/// Draws list markers over the transparent marker glyphs, indented to their level:
/// filled dots → hollow rings → small squares for bullets; rounded accent numbers
/// (`1.`, `1a.`, `i.`) for numbered items; rounded checkboxes (vermilion fill with an
/// SF Symbol checkmark when checked) for checklists.
nonisolated final class MarkerLayoutManager: NSLayoutManager {
    private static let checkmark: NSImage? = {
        let configuration = NSImage.SymbolConfiguration(pointSize: 9.5, weight: .heavy)
            .applying(NSImage.SymbolConfiguration(paletteColors: [AppKitPalette.onAccent]))
        return NSImage(systemSymbolName: "checkmark", accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration)
    }()

    override func drawBackground(forGlyphRange glyphsToShow: NSRange, at origin: NSPoint) {
        super.drawBackground(forGlyphRange: glyphsToShow, at: origin)
        guard let storage = textStorage, numberOfGlyphs > 0, glyphsToShow.length > 0 else { return }
        let ns = storage.string as NSString
        guard ns.length > 0 else { return }

        // Widen the range to whole lines so a marker is drawn whenever any part of its line
        // is redrawn (e.g. a selection highlight or an insertion point invalidation).
        let firstChar = characterIndexForGlyph(at: min(glyphsToShow.location, numberOfGlyphs - 1))
        let lastChar = characterIndexForGlyph(at: min(NSMaxRange(glyphsToShow) - 1, numberOfGlyphs - 1))
        let firstLine = ns.lineRange(for: NSRange(location: min(firstChar, ns.length - 1), length: 0))
        let lastLine = ns.lineRange(for: NSRange(location: min(lastChar, ns.length - 1), length: 0))
        let chars = NSRange(location: firstLine.location, length: NSMaxRange(lastLine) - firstLine.location)
        let glyphRange = self.glyphRange(forCharacterRange: chars, actualCharacterRange: nil)

        var glyphIndex = glyphRange.location
        let glyphEnd = NSMaxRange(glyphRange)
        var lastDrawnLine = -1
        while glyphIndex < glyphEnd {
            var lineGlyphRange = NSRange(location: 0, length: 0)
            let fragment = lineFragmentRect(forGlyphAt: glyphIndex, effectiveRange: &lineGlyphRange)
            guard lineGlyphRange.length > 0 else { break }
            let charIndex = characterIndexForGlyph(at: lineGlyphRange.location)
            let lineRange = ns.lineRange(for: NSRange(location: charIndex, length: 0))
            // Only the first fragment of a line that starts with a marker gets a drawn marker.
            if charIndex == lineRange.location, charIndex != lastDrawnLine {
                lastDrawnLine = charIndex
                let line = ns.substring(with: lineRange)
                if let marker = MarkdownText.marker(ofLine: line) {
                    let used = lineFragmentUsedRect(forGlyphAt: glyphIndex, effectiveRange: nil)
                    draw(
                        marker, line: line,
                        fragment: fragment.offsetBy(dx: origin.x, dy: origin.y),
                        usedRect: used.offsetBy(dx: origin.x, dy: origin.y))
                }
            }
            glyphIndex = NSMaxRange(lineGlyphRange)
        }
    }

    private func draw(_ marker: LineMarker, line: String, fragment: NSRect, usedRect: NSRect) {
        let indent = String(repeating: " ", count: marker.indentLength)
        let indentWidth = (indent as NSString).size(withAttributes: [.font: FocusTextView.baseFont]).width
        let markerX = fragment.minX + indentWidth
        let centerY = usedRect.midY

        switch marker.kind {
        case .bullet:
            AppKitPalette.accent.setFill()
            AppKitPalette.accent.setStroke()
            switch marker.level {
            case 0:
                let diameter: CGFloat = 6
                NSBezierPath(ovalIn: NSRect(
                    x: markerX + 1.5, y: centerY - diameter / 2, width: diameter, height: diameter)).fill()
            case 1:
                let diameter: CGFloat = 6.5
                let ring = NSBezierPath(ovalIn: NSRect(
                    x: markerX + 1.25, y: centerY - diameter / 2, width: diameter, height: diameter))
                ring.lineWidth = 1.5
                ring.stroke()
            default:
                let side: CGFloat = 5.2
                NSBezierPath(roundedRect: NSRect(
                    x: markerX + 1.9, y: centerY - side / 2, width: side, height: side),
                    xRadius: 1.4, yRadius: 1.4).fill()
            }

        case .checkbox:
            // Rounded-square checkbox: a bold coral outline when
            // unchecked, a coral fill with an SF Symbol checkmark when checked.
            let side: CGFloat = 14
            let box = NSRect(x: markerX + 0.5, y: centerY - side / 2 + 0.5, width: side, height: side)
            let shape = NSBezierPath(roundedRect: box.insetBy(dx: 1, dy: 1), xRadius: 4, yRadius: 4)
            if marker.checked {
                AppKitPalette.accent.setFill()
                shape.fill()
                if let check = Self.checkmark {
                    let size = check.size
                    let inner = box.insetBy(dx: 1, dy: 1)
                    let rect = NSRect(
                        x: inner.midX - size.width / 2, y: inner.midY - size.height / 2,
                        width: size.width, height: size.height)
                    check.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
                }
            } else {
                AppKitPalette.accent.withAlphaComponent(0.05).setFill()
                shape.fill()
                AppKitPalette.accent.setStroke()
                shape.lineWidth = 1.8
                shape.stroke()
            }

        case .numbered:
            // The marker's own text ("1. ", "1a. ", "ii. ") tells us its slot width in the number font.
            let ns = line as NSString
            guard marker.indentLength + marker.length <= ns.length else { break }
            let slot = ns.substring(with: NSRange(location: marker.indentLength, length: marker.length))
            let label = slot.trimmingCharacters(in: .whitespaces) as NSString
            let font = FocusTextView.numberFont
            let attributes: [NSAttributedString.Key: Any] = [
                .font: font, .foregroundColor: AppKitPalette.accentText,
            ]
            let slotWidth = (slot as NSString).size(withAttributes: [.font: font]).width
            let spaceWidth = (" " as NSString).size(withAttributes: [.font: font]).width
            let size = label.size(withAttributes: attributes)
            let x = markerX + slotWidth - spaceWidth - size.width
            let y = centerY - size.height / 2
            label.draw(at: NSPoint(x: x, y: y), withAttributes: attributes)

        case .quote, .heading:
            break
        }
    }
}

/// Plain-text view with lightweight Markdown-ish list behavior.
@MainActor
final class FocusTextView: NSTextView {
    nonisolated(unsafe) static let baseFont = NSFont.systemFont(ofSize: 14, weight: .regular)
    static let lineSpacing: CGFloat = 5
    /// Semibold sans digits for numbered markers (`1.`, `1a.`, `i.`), drawn by `MarkerLayoutManager`.
    nonisolated(unsafe) static let numberFont: NSFont = NSFont.systemFont(ofSize: 13.5, weight: .semibold)

    private var isProgrammatic = false

    func configure() {
        isEditable = true
        isSelectable = true
        isRichText = false
        importsGraphics = false
        allowsUndo = true
        usesFontPanel = false
        usesFindBar = false
        isAutomaticQuoteSubstitutionEnabled = false
        isAutomaticDashSubstitutionEnabled = false
        isAutomaticTextReplacementEnabled = false
        isAutomaticSpellingCorrectionEnabled = false
        isContinuousSpellCheckingEnabled = false
        isGrammarCheckingEnabled = false
        isAutomaticLinkDetectionEnabled = false
        isAutomaticTextCompletionEnabled = false
        drawsBackground = false
        backgroundColor = .clear
        textContainerInset = NSSize(width: 0, height: 4)
        insertionPointColor = AppKitPalette.accent

        isVerticallyResizable = true
        isHorizontallyResizable = false
        autoresizingMask = []
        minSize = .zero
        maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = Self.lineSpacing
        defaultParagraphStyle = paragraph
        typingAttributes = Self.baseAttributes()
        font = Self.baseFont
        textColor = AppKitPalette.textSecondary
    }

    static func baseAttributes() -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = lineSpacing
        return [
            .font: baseFont,
            .foregroundColor: AppKitPalette.textSecondary,
            .paragraphStyle: paragraph,
        ]
    }

    /// macOS smart punctuation can turn a second typed space after a word into `". "` (system
    /// "Add period with double-space"). In a notes editor double spaces are content, so when a
    /// space key press arrives as that replacement, keep the two spaces instead.
    nonisolated static func insertionReplacingDoubleSpacePeriod(
        _ string: Any, replacementRange: NSRange, in text: String, isSpaceKeyPress: Bool
    ) -> String? {
        guard isSpaceKeyPress, (string as? String) == ". ", replacementRange.length == 1,
              replacementRange.location >= 0,
              replacementRange.location < (text as NSString).length,
              (text as NSString).character(at: replacementRange.location) == 0x20
        else { return nil }
        return "  "
    }

    override func insertText(_ string: Any, replacementRange: NSRange) {
        let event = NSApp.currentEvent
        let isSpaceKeyPress = event?.type == .keyDown && event?.keyCode == 49
        if let replacement = Self.insertionReplacingDoubleSpacePeriod(
            string, replacementRange: replacementRange, in: self.string, isSpaceKeyPress: isSpaceKeyPress
        ) {
            super.insertText(replacement, replacementRange: replacementRange)
            return
        }
        super.insertText(string, replacementRange: replacementRange)
    }

    // MARK: Key handling

    override func doCommand(by selector: Selector) {
        // Let the input method handle keys while it is composing marked text.
        guard !hasMarkedText() else {
            super.doCommand(by: selector)
            return
        }
        if selector == #selector(NSResponder.insertNewline(_:)) { handleNewline(); return }
        if selector == #selector(NSResponder.deleteBackward(_:)) { handleBackspace(); return }
        if selector == #selector(NSResponder.insertTab(_:)) { handleIndent(); return }
        if selector == #selector(NSResponder.insertBacktab(_:)) { handleOutdent(); return }
        super.doCommand(by: selector)
    }

    override func insertTab(_ sender: Any?) {
        guard !hasMarkedText() else {
            super.insertTab(sender)
            return
        }
        handleIndent()
    }

    override func insertBacktab(_ sender: Any?) {
        guard !hasMarkedText() else {
            super.insertBacktab(sender)
            return
        }
        handleOutdent()
    }

    /// Tab on a list item: nest it one level deeper with the sub-marker for that level.
    /// Non-list lines and the deepest level stay put (no stray tab characters).
    private func handleIndent() {
        guard let edit = MarkdownText.indent(in: string, selection: selectedRange()) else { return }
        apply(edit)
    }

    /// Shift-Tab on a nested item: move it one level out and relabel it.
    private func handleOutdent() {
        guard let edit = MarkdownText.outdent(in: string, selection: selectedRange()) else { return }
        apply(edit)
    }

    /// Return continues bullets, numbered items, checkboxes, and quotes at the same level.
    /// On an empty top-level item it removes the marker; on an empty nested item it outdents it.
    private func handleNewline() {
        guard selectedRange().length == 0 else {
            super.doCommand(by: #selector(NSResponder.insertNewline(_:)))
            return
        }
        let cursor = selectedRange().location
        if let edit = MarkdownText.newlineContinuation(in: string, cursor: cursor) {
            apply(edit)
        } else {
            super.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        }
    }

    /// Backspace right after an empty marker removes it, or outdents a nested item.
    private func handleBackspace() {
        guard selectedRange().length == 0 else {
            super.doCommand(by: #selector(NSResponder.deleteBackward(_:)))
            return
        }
        let cursor = selectedRange().location
        if let edit = MarkdownText.removeMarkerBeforeCaret(in: string, cursor: cursor) {
            apply(edit)
        } else {
            super.doCommand(by: #selector(NSResponder.deleteBackward(_:)))
        }
    }

    // MARK: Typing conversion and change notifications

    override func didChangeText() {
        super.didChangeText()
        guard !isProgrammatic else { return }
        convertTypedMarker()
    }

    /// `- ` and `* ` become a bullet, `[ ] ` and `- [ ] ` become a checkbox, as you type.
    private func convertTypedMarker() {
        guard !hasMarkedText(), selectedRange().length == 0 else { return }
        let cursor = selectedRange().location
        guard let edit = MarkdownText.typingConversion(in: string, cursor: cursor) else { return }
        apply(edit)
    }

    // MARK: Clickable checkboxes

    override func mouseDown(with event: NSEvent) {
        guard event.clickCount == 1, let layoutManager, let textContainer else {
            super.mouseDown(with: event)
            return
        }
        let point = convert(event.locationInWindow, from: nil)
        let glyphIndex = layoutManager.glyphIndex(for: point, in: textContainer)
        let charIndex = layoutManager.characterIndexForGlyph(at: glyphIndex)
        if MarkdownText.isCheckboxMarker(at: charIndex, in: string),
           let edit = MarkdownText.toggleCheckbox(at: charIndex, in: string) {
            window?.makeFirstResponder(self)
            apply(edit)
            return
        }
        super.mouseDown(with: event)
    }

    // MARK: Format bar and menu commands

    /// Runs one of the line/inline rules on the current text and selection.
    /// (Not named `perform`, which NSObject already uses for selectors.)
    fileprivate func edit(_ transform: (String, NSRange) -> TextEdit?) {
        window?.makeFirstResponder(self)
        guard let result = transform(string, selectedRange()) else { return }
        apply(result)
    }

    func performLine(_ prefix: LinePrefix) {
        edit { text, selection in MarkdownText.toggleLinePrefix(prefix, in: text, selection: selection) }
    }

    /// Applies an edit through the undo manager, keeping the caret where the edit says.
    func apply(_ edit: TextEdit) {
        guard shouldChangeText(in: edit.range, replacementString: edit.replacement) else { return }
        isProgrammatic = true
        textStorage?.replaceCharacters(in: edit.range, with: edit.replacement)
        setSelectedRange(edit.selection)
        didChangeText()
        isProgrammatic = false
        scrollRangeToVisible(edit.selection)
        typingAttributes = Self.baseAttributes()
    }

    // MARK: Markdown-ish styling (attributes only; `.string` stays plain text)

    private func headingLevel(in line: String) -> (markerLength: Int, level: Int)? {
        if line.hasPrefix("### ") { return (4, 3) }
        if line.hasPrefix("## ") { return (3, 2) }
        if line.hasPrefix("# ") { return (2, 1) }
        return nil
    }

    private func italicFont(_ base: NSFont) -> NSFont {
        NSFontManager.shared.convert(base, toHaveTrait: .italicFontMask)
    }

    func applyStyling() {
        guard !hasMarkedText(), let storage = textStorage else { return }
        let ns = string as NSString
        let full = NSRange(location: 0, length: ns.length)
        let baseAttributes = Self.baseAttributes()
        let dim = AppKitPalette.textTertiary
        let strong = AppKitPalette.textPrimary

        storage.beginEditing()
        storage.setAttributes(baseAttributes, range: full)

        if ns.length > 0 {
            var index = 0
            while index < ns.length {
                let lineRange = ns.lineRange(for: NSRange(location: index, length: 0))
                let line = ns.substring(with: lineRange)

                // Headings: larger bold sans text, dim marker.
                if let heading = headingLevel(in: line) {
                    let size: CGFloat = heading.level == 1 ? 17.5 : (heading.level == 2 ? 16 : 15)
                    storage.addAttributes(
                        [.font: NSFont.systemFont(ofSize: size, weight: .bold), .foregroundColor: strong],
                        range: lineRange)
                    storage.addAttribute(
                        .foregroundColor, value: dim,
                        range: NSRange(location: lineRange.location, length: heading.markerLength))
                    index = NSMaxRange(lineRange)
                    continue
                }

                // Quotes: dim marker, italic softer text; inline styles still apply inside.
                if line.hasPrefix("> ") {
                    storage.addAttribute(
                        .foregroundColor, value: dim,
                        range: NSRange(location: lineRange.location, length: 2))
                    if lineRange.length > 2 {
                        let rest = NSRange(location: lineRange.location + 2, length: lineRange.length - 2)
                        storage.addAttributes(
                            [.font: italicFont(Self.baseFont), .foregroundColor: AppKitPalette.textSecondary],
                            range: rest)
                    }
                    styleInline(in: lineRange, line: line, storage: storage)
                    index = NSMaxRange(lineRange)
                    continue
                }

                // List markers: indent and marker characters stay in the text, but their glyphs
                // are hidden; `MarkerLayoutManager` draws the dot, ring, square, number, or
                // checkbox in their place at the marker's indent.
                if let marker = MarkdownText.marker(ofLine: line) {
                    let markerStart = lineRange.location + marker.indentLength
                    let markerLength = min(marker.length, max(0, NSMaxRange(lineRange) - markerStart))
                    let markerRange = NSRange(location: markerStart, length: markerLength)

                    // Hanging indent: wrapped continuation lines align under the text after the marker.
                    let lineString = line as NSString
                    let indentWidth = (String(repeating: " ", count: marker.indentLength) as NSString)
                        .size(withAttributes: [.font: Self.baseFont]).width
                    let markerString = markerLength > 0
                        ? lineString.substring(with: NSRange(location: marker.indentLength, length: markerLength))
                        : ""
                    let markerWidth = (markerString as NSString)
                        .size(withAttributes: [.font: marker.kind == .numbered ? Self.numberFont : Self.baseFont]).width
                    let paragraph = NSMutableParagraphStyle()
                    paragraph.lineSpacing = Self.lineSpacing
                    paragraph.firstLineHeadIndent = 0
                    paragraph.headIndent = indentWidth + markerWidth
                    storage.addAttribute(.paragraphStyle, value: paragraph, range: lineRange)

                    switch marker.kind {
                    case .checkbox:
                        storage.addAttributes(
                            [.font: Self.baseFont, .foregroundColor: NSColor.clear], range: markerRange)
                        if marker.checked, lineRange.length > marker.indentLength + markerLength {
                            let rest = NSRange(
                                location: markerStart + markerLength,
                                length: lineRange.length - marker.indentLength - markerLength)
                            storage.addAttributes(
                                [.foregroundColor: dim, .strikethroughStyle: NSUnderlineStyle.single.rawValue],
                                range: rest)
                        }
                    case .bullet:
                        storage.addAttributes(
                            [.font: Self.baseFont, .foregroundColor: NSColor.clear], range: markerRange)
                    case .numbered:
                        storage.addAttributes(
                            [.font: Self.numberFont, .foregroundColor: NSColor.clear], range: markerRange)
                    case .quote, .heading:
                        break
                    }
                }

                styleInline(in: lineRange, line: line, storage: storage)
                index = NSMaxRange(lineRange)
            }
        }
        storage.endEditing()
        typingAttributes = baseAttributes
    }

    /// Bold, italic, strikethrough, and inline code inside a line; markers stay visible but dim.
    private func styleInline(in lineRange: NSRange, line: String, storage: NSTextStorage) {
        let ns = line as NSString
        let dim = AppKitPalette.textTertiary
        let strong = AppKitPalette.textPrimary

        func dimMarkers(whole: NSRange, inner: NSRange, markerLength: Int) {
            let left = NSRange(location: lineRange.location + whole.location, length: markerLength)
            let rightLength = whole.location + whole.length - (inner.location + inner.length)
            storage.addAttribute(.foregroundColor, value: dim, range: left)
            if rightLength > 0 {
                let right = NSRange(location: lineRange.location + inner.location + inner.length, length: rightLength)
                storage.addAttribute(.foregroundColor, value: dim, range: right)
            }
        }

        if let regex = try? NSRegularExpression(pattern: "`([^`]+)`") {
            for match in regex.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                let whole = match.range, inner = match.range(at: 1)
                let absolute = NSRange(location: lineRange.location + inner.location, length: inner.length)
                storage.addAttributes(
                    [
                        .font: NSFont.monospacedSystemFont(ofSize: 12.5, weight: .medium),
                        .foregroundColor: strong,
                        .backgroundColor: AppKitPalette.codeFill,
                    ], range: absolute)
                dimMarkers(whole: whole, inner: inner, markerLength: 1)
            }
        }
        if let regex = try? NSRegularExpression(pattern: "\\*\\*([^*]+)\\*\\*") {
            for match in regex.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                let whole = match.range, inner = match.range(at: 1)
                let absolute = NSRange(location: lineRange.location + inner.location, length: inner.length)
                storage.addAttributes(
                    [.font: NSFont.systemFont(ofSize: 14, weight: .semibold), .foregroundColor: strong],
                    range: absolute)
                dimMarkers(whole: whole, inner: inner, markerLength: 2)
            }
        }
        if let regex = try? NSRegularExpression(pattern: "~~([^~]+)~~") {
            for match in regex.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                let whole = match.range, inner = match.range(at: 1)
                let absolute = NSRange(location: lineRange.location + inner.location, length: inner.length)
                storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: absolute)
                dimMarkers(whole: whole, inner: inner, markerLength: 2)
            }
        }
        if let regex = try? NSRegularExpression(pattern: "(?<!\\*)\\*([^*]+)\\*(?!\\*)") {
            for match in regex.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                let whole = match.range, inner = match.range(at: 1)
                let absolute = NSRange(location: lineRange.location + inner.location, length: inner.length)
                storage.addAttribute(.font, value: italicFont(Self.baseFont), range: absolute)
                dimMarkers(whole: whole, inner: inner, markerLength: 1)
            }
        }
    }
}
