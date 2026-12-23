import Foundation

/// Prefixes the format bar can toggle on the current line.
public enum LinePrefix: Equatable, Sendable {
    case bullet, numbered, checkbox
}

public enum LineKind: Equatable, Sendable {
    case bullet, numbered, checkbox, quote, heading(Int)
}

/// A list marker at the start of a line, after any leading spaces (2 spaces per level, 0…2).
public struct LineMarker: Equatable, Sendable {
    /// UTF-16 length of the marker itself (including its trailing space), excluding the indent.
    public let length: Int
    /// UTF-16 length of the leading spaces before the marker.
    public let indentLength: Int
    public let kind: LineKind
    public let checked: Bool
    /// Major number for numbered items: its own for level 0, the parent's for level 1.
    public let number: Int?
    /// 1-based position within this level's own style: number (L0), letter (L1), roman (L2).
    public let sequence: Int?

    public init(
        length: Int, indentLength: Int = 0, kind: LineKind, checked: Bool = false,
        number: Int? = nil, sequence: Int? = nil
    ) {
        self.length = length
        self.indentLength = indentLength
        self.kind = kind
        self.checked = checked
        self.number = number
        self.sequence = sequence
    }

    /// Nesting depth, 0…2, from the leading spaces.
    public var level: Int {
        min(MarkdownText.maxLevel, max(0, indentLength / MarkdownText.indentWidth))
    }

    public var isList: Bool {
        switch kind {
        case .bullet, .numbered, .checkbox: true
        case .quote, .heading: false
        }
    }
}

/// A minimal replacement to apply to a text view: replace `range` with `replacement`,
/// then select `selection`. Ranges and selections are UTF-16, as NSTextView uses.
public struct TextEdit: Equatable, Sendable {
    public var range: NSRange
    public var replacement: String
    public var selection: NSRange

    public init(range: NSRange, replacement: String, selection: NSRange) {
        self.range = range
        self.replacement = replacement
        self.selection = selection
    }

    /// The whole text after applying this edit. Used by tests.
    public func applying(to text: String) -> String {
        (text as NSString).replacingCharacters(in: range, with: replacement)
    }
}

/// The lightweight Markdown-ish rules of the Context editor. The Context stays plain text;
/// these functions decide what a format-bar button, Tab, Return, or Backspace does to it.
///
/// Nesting uses 2 spaces per level (up to 2 levels). Markers by level:
/// - bullets:    `• ` → `◦ ` → `▪ `
/// - numbered:   `1. ` → `1a. `, `1b. ` → `i. `, `ii. ` (lowercase roman)
/// - checklists: `☐ ` / `☑ ` at every level
public enum MarkdownText {
    public static let maxLevel = 2
    public static let indentWidth = 2
    public static let bulletGlyphs = ["• ", "◦ ", "▪ "]
    public static let bulletMarker = "• "
    public static let uncheckedMarker = "☐ "
    public static let checkedMarker = "☑ "
    public static let indentUnit = "  "

    // MARK: Labels and glyphs

    public static func indent(for level: Int) -> String {
        String(repeating: indentUnit, count: min(max(0, level), maxLevel))
    }

    /// 1 → a, 26 → z, 27 → aa, 28 → ab …
    public static func letterLabel(_ value: Int) -> String {
        var n = max(1, value)
        var result = ""
        while n > 0 {
            n -= 1
            result = String(UnicodeScalar(97 + n % 26)!) + result
            n /= 26
        }
        return result
    }

    public static func letterNumber(_ text: String) -> Int? {
        guard !text.isEmpty else { return nil }
        var total = 0
        for scalar in text.lowercased().unicodeScalars {
            guard scalar.value >= 97, scalar.value <= 122 else { return nil }
            total = total * 26 + Int(scalar.value - 97 + 1)
        }
        return total
    }

    /// 1 → i, 4 → iv, 9 → ix, 14 → xiv.
    public static func romanLabel(_ value: Int) -> String {
        let table: [(Int, String)] = [
            (1000, "m"), (900, "cm"), (500, "d"), (400, "cd"), (100, "c"), (90, "xc"),
            (50, "l"), (40, "xl"), (10, "x"), (9, "ix"), (5, "v"), (4, "iv"), (1, "i"),
        ]
        var n = max(1, value)
        var out = ""
        for (amount, symbol) in table {
            while n >= amount {
                out += symbol
                n -= amount
            }
        }
        return out
    }

    /// Parses a canonical lowercase roman numeral (`i`, `ii`, `iv`, …); nil otherwise.
    public static func romanValue(_ text: String) -> Int? {
        let map: [Character: Int] = ["i": 1, "v": 5, "x": 10, "l": 50, "c": 100, "d": 500, "m": 1000]
        let characters = Array(text.lowercased())
        guard !characters.isEmpty else { return nil }
        var total = 0
        var previous = 0
        for character in characters.reversed() {
            guard let value = map[character] else { return nil }
            if value < previous { total -= value } else { total += value; previous = value }
        }
        guard total > 0, romanLabel(total) == text.lowercased() else { return nil }
        return total
    }

    /// The label without its trailing space: `3`, `1a`, `ii`.
    public static func numberLabel(level: Int, number: Int?, sequence: Int) -> String {
        switch level {
        case 0: return "\(number ?? sequence)."
        case 1: return "\(number ?? 1)\(letterLabel(sequence))."
        default: return "\(romanLabel(sequence))."
        }
    }

    /// The marker string for a kind and level, including its trailing space.
    public static func markerText(
        kind: LineKind, level: Int, number: Int? = nil, sequence: Int? = nil, checked: Bool = false
    ) -> String {
        let clamped = min(max(0, level), maxLevel)
        switch kind {
        case .bullet:
            return bulletGlyphs[clamped]
        case .checkbox:
            return checked ? checkedMarker : uncheckedMarker
        case .numbered:
            return numberLabel(level: clamped, number: number, sequence: sequence ?? 1) + " "
        case .quote:
            return "> "
        case .heading(let headingLevel):
            return String(repeating: "#", count: headingLevel) + " "
        }
    }

    // MARK: Parsing

    private static func isDigit(_ character: unichar) -> Bool { character >= 48 && character <= 57 }

    private static func isLetter(_ character: unichar) -> Bool {
        (character >= 65 && character <= 90) || (character >= 97 && character <= 122)
    }

    private static func parsePlainNumber(_ rest: String) -> (length: Int, number: Int)? {
        let ns = rest as NSString
        var digits = 0
        while digits < ns.length, isDigit(ns.character(at: digits)) { digits += 1 }
        guard digits > 0, ns.length >= digits + 2 else { return nil }
        guard ns.substring(with: NSRange(location: digits, length: 2)) == ". " else { return nil }
        return (digits + 2, Int(ns.substring(to: digits)) ?? 1)
    }

    private static func parseSubNumber(_ rest: String, indentLength: Int) -> LineMarker? {
        let ns = rest as NSString
        var digits = 0
        while digits < ns.length, isDigit(ns.character(at: digits)) { digits += 1 }
        guard digits > 0 else { return nil }
        var letters = 0
        while digits + letters < ns.length, isLetter(ns.character(at: digits + letters)) { letters += 1 }
        guard letters > 0, ns.length >= digits + letters + 2 else { return nil }
        guard ns.substring(with: NSRange(location: digits + letters, length: 2)) == ". " else { return nil }
        let number = Int(ns.substring(to: digits)) ?? 1
        let token = ns.substring(with: NSRange(location: digits, length: letters))
        let sequence = letterNumber(token) ?? 1
        return LineMarker(
            length: digits + letters + 2, indentLength: indentLength, kind: .numbered,
            number: number, sequence: sequence)
    }

    private static func parseRomanNumber(_ rest: String, indentLength: Int) -> LineMarker? {
        let ns = rest as NSString
        var letters = 0
        while letters < ns.length, UnicodeScalar(ns.character(at: letters)).map({ "ivxlcdm".unicodeScalars.contains($0) }) == true {
            letters += 1
        }
        guard letters > 0, ns.length >= letters + 2 else { return nil }
        guard ns.substring(with: NSRange(location: letters, length: 2)) == ". " else { return nil }
        let token = ns.substring(to: letters)
        guard let value = romanValue(token) else { return nil }
        return LineMarker(length: letters + 2, indentLength: indentLength, kind: .numbered, sequence: value)
    }

    /// Recognizes the indent and marker at the start of a line, if any.
    public static func marker(ofLine line: String) -> LineMarker? {
        let ns = line as NSString
        var spaces = 0
        while spaces < ns.length, ns.character(at: spaces) == 0x20 { spaces += 1 }
        let indentLength = spaces
        let rest = ns.substring(from: min(spaces, ns.length))
        let level = min(maxLevel, indentLength / indentWidth)

        // Markdown-ish checkboxes first, so "- [ ] " and "* [x] " (typed or pasted) win over
        // the bullet shorthands "- " and "* ".
        let checkboxes: [(String, Bool)] = [
            ("☑ ", true), ("☐ ", false), ("[x] ", true), ("[X] ", true), ("[ ] ", false),
            ("- [x] ", true), ("- [X] ", true), ("- [ ] ", false),
            ("* [x] ", true), ("* [X] ", true), ("* [ ] ", false),
        ]
        for (glyph, checked) in checkboxes where rest.hasPrefix(glyph) {
            return LineMarker(
                length: (glyph as NSString).length, indentLength: indentLength, kind: .checkbox, checked: checked)
        }

        for glyph in bulletGlyphs where rest.hasPrefix(glyph) {
            return LineMarker(length: (glyph as NSString).length, indentLength: indentLength, kind: .bullet)
        }
        if rest.hasPrefix("- ") || rest.hasPrefix("* ") {
            return LineMarker(length: 2, indentLength: indentLength, kind: .bullet)
        }

        if indentLength == 0 {
            for (prefix, headingLevel) in [("### ", 3), ("## ", 2), ("# ", 1)] where rest.hasPrefix(prefix) {
                return LineMarker(length: (prefix as NSString).length, kind: .heading(headingLevel))
            }
            if rest.hasPrefix("> ") { return LineMarker(length: 2, kind: .quote) }
        }
        if level == 0 {
            if let plain = parsePlainNumber(rest) {
                return LineMarker(
                    length: plain.length, kind: .numbered, number: plain.number, sequence: plain.number)
            }
            return nil
        }
        if level == 1 {
            if let sub = parseSubNumber(rest, indentLength: indentLength) { return sub }
            // A plain "1. " that was indented by hand is still a numbered line at this level.
            if let plain = parsePlainNumber(rest) {
                return LineMarker(
                    length: plain.length, indentLength: indentLength, kind: .numbered,
                    number: plain.number, sequence: plain.number)
            }
            return nil
        }
        return parseRomanNumber(rest, indentLength: indentLength)
    }

    public static func lineRange(in text: String, at location: Int) -> NSRange {
        let ns = text as NSString
        let clamped = min(max(0, location), ns.length)
        return ns.lineRange(for: NSRange(location: clamped, length: 0))
    }

    public static func lines(of text: String) -> [String] {
        text.components(separatedBy: "\n")
    }

    /// 0-based index of the line that starts at `lineStart`.
    private static func lineIndex(atLineStart lineStart: Int, in text: String) -> Int {
        let ns = text as NSString
        let prefix = ns.substring(to: min(max(0, lineStart), ns.length))
        return prefix.reduce(0) { $1 == "\n" ? $0 + 1 : $0 }
    }

    private static func clampedSelection(_ selection: NSRange, in ns: NSString) -> NSRange {
        let location = min(max(0, selection.location), ns.length)
        let length = min(max(0, selection.length), ns.length - location)
        return NSRange(location: location, length: length)
    }

    /// Caret (or selection) after replacing `range` with `replacement`, for a selection that
    /// starts inside or after the replaced range.
    private static func updatedSelection(after range: NSRange, replacement: String, old selection: NSRange) -> NSRange {
        let newLength = (replacement as NSString).length
        let end = NSMaxRange(range)
        if selection.length > 0 {
            let location = selection.location < range.location
                ? selection.location
                : range.location + newLength + max(0, selection.location - end)
            return NSRange(location: location, length: selection.length)
        }
        if selection.location <= range.location { return NSRange(location: range.location + newLength, length: 0) }
        if selection.location < end { return NSRange(location: range.location + newLength, length: 0) }
        return NSRange(location: selection.location - range.length + newLength, length: 0)
    }

    // MARK: Context around a line

    /// The next sequence value for a numbered item at `level` on the line at `index`.
    static func nextSequence(in lines: [String], before index: Int, level: Int, number: Int?) -> Int {
        var cursor = index - 1
        while cursor >= 0 {
            guard let candidate = marker(ofLine: lines[cursor]) else { break }
            if candidate.level > level {
                cursor -= 1 // a child of the previous sibling; keep looking
                continue
            }
            if candidate.level == level {
                guard case .numbered = candidate.kind else { break }
                if level == 1, candidate.number != number { break }
                return (candidate.sequence ?? 0) + 1
            }
            break // reached a parent level
        }
        return 1
    }

    /// The major number of the nearest preceding level-0 numbered item (for `1a.` children).
    static func parentNumber(in lines: [String], before index: Int, fallback: Int) -> Int {
        var cursor = index - 1
        while cursor >= 0 {
            if let candidate = marker(ofLine: lines[cursor]), candidate.level == 0 {
                if case .numbered = candidate.kind { return candidate.number ?? fallback }
                return fallback
            }
            cursor -= 1
        }
        return fallback
    }

    /// The major number for a level-1 item being promoted from level 2.
    private static func grandParentNumber(in lines: [String], before index: Int, fallback: Int) -> Int {
        var cursor = index - 1
        while cursor >= 0 {
            if let candidate = marker(ofLine: lines[cursor]), candidate.level <= 1 {
                if case .numbered = candidate.kind { return candidate.number ?? fallback }
                return fallback
            }
            cursor -= 1
        }
        return fallback
    }

    /// The number a top-level item takes when promoted from a nested level.
    private static func nextTopLevelNumber(in lines: [String], before index: Int) -> Int {
        var cursor = index - 1
        while cursor >= 0 {
            if let candidate = marker(ofLine: lines[cursor]), candidate.level == 0 {
                if case .numbered = candidate.kind, let number = candidate.number { return number + 1 }
                return 1
            }
            cursor -= 1
        }
        return 1
    }

    // MARK: Line prefixes (format bar: Bullet, Numbered, Checklist)

    /// Toggles a bullet, numbered or checklist marker on the line containing the selection.
    /// The next number or letter is derived from the siblings above the line.
    public static func toggleLinePrefix(_ prefix: LinePrefix, in text: String, selection: NSRange) -> TextEdit? {
        let ns = text as NSString
        let sel = clampedSelection(selection, in: ns)
        let lineRange = ns.lineRange(for: NSRange(location: sel.location, length: 0))
        let line = ns.substring(with: lineRange)
        let existing = marker(ofLine: line)
        let leadingSpaces = line.prefix(while: { $0 == " " }).count
        let level = existing?.level ?? min(maxLevel, leadingSpaces / indentWidth)
        let all = lines(of: text)
        let index = lineIndex(atLineStart: lineRange.location, in: text)

        let wanted: LineKind
        let insert: String
        switch prefix {
        case .bullet:
            wanted = .bullet
            insert = markerText(kind: .bullet, level: level)
        case .checkbox:
            wanted = .checkbox
            insert = uncheckedMarker
        case .numbered:
            wanted = .numbered
            let major = existing?.number ?? (level == 1 ? parentNumber(in: all, before: index, fallback: 1) : 1)
            let sequence = nextSequence(
                in: all, before: index, level: level, number: level == 1 ? major : nil)
            if level == 0 {
                insert = "\(sequence). " // top-level items are their own number
            } else {
                insert = markerText(kind: .numbered, level: level, number: major, sequence: sequence)
            }
        }

        if let existing, existing.kind == wanted {
            // Same kind again removes the marker; an indented item loses its indent with it.
            let range = NSRange(location: lineRange.location, length: existing.indentLength + existing.length)
            return TextEdit(range: range, replacement: "", selection: updatedSelection(after: range, replacement: "", old: sel))
        }
        if let existing {
            let range = NSRange(location: lineRange.location + existing.indentLength, length: existing.length)
            return TextEdit(range: range, replacement: insert, selection: updatedSelection(after: range, replacement: insert, old: sel))
        }
        // A plain line that is already indented gets the marker for its indent level after the spaces.
        let range = NSRange(location: lineRange.location + leadingSpaces, length: 0)
        return TextEdit(range: range, replacement: insert, selection: updatedSelection(after: range, replacement: insert, old: sel))
    }

    /// Cycles Heading 1 → Heading 2 → Heading 3 → body text on the current line.
    /// On a list item, the list marker is replaced by Heading 1.
    public static func cycleHeading(in text: String, selection: NSRange) -> TextEdit? {
        let ns = text as NSString
        let sel = clampedSelection(selection, in: ns)
        let lineRange = ns.lineRange(for: NSRange(location: sel.location, length: 0))
        let line = ns.substring(with: lineRange)
        let lineLength = (line as NSString).length

        let removeLength: Int
        let next: String
        if let existing = marker(ofLine: line) {
            if case .heading(let level) = existing.kind {
                removeLength = existing.length
                switch level {
                case 1: next = "## "
                case 2: next = "### "
                default: next = ""
                }
            } else {
                removeLength = existing.indentLength + existing.length
                next = "# "
            }
        } else {
            removeLength = 0
            next = "# "
        }
        let range = NSRange(location: lineRange.location, length: removeLength)
        let offsetInLine = sel.location - lineRange.location
        let newOffset = offsetInLine >= removeLength
            ? offsetInLine - removeLength + (next as NSString).length
            : (next as NSString).length
        let caret = lineRange.location + min(newOffset, lineLength - removeLength + (next as NSString).length)
        return TextEdit(range: range, replacement: next, selection: NSRange(location: caret, length: 0))
    }

    // MARK: Inline styles (Bold, Italic, Strikethrough, Code)

    /// Wraps the selection in `marker` (`**`, `*`, `~~`, `` ` ``), or unwraps it when already wrapped.
    /// With no selection it inserts the pair and places the caret between the markers.
    public static func toggleInline(_ marker: String, in text: String, selection: NSRange) -> TextEdit? {
        let ns = text as NSString
        let sel = clampedSelection(selection, in: ns)
        let markerLength = (marker as NSString).length
        guard markerLength > 0 else { return nil }

        if sel.length == 0 {
            return TextEdit(
                range: NSRange(location: sel.location, length: 0), replacement: marker + marker,
                selection: NSRange(location: sel.location + markerLength, length: 0))
        }

        let selected = ns.substring(with: sel)
        let selectedLength = (selected as NSString).length
        if selectedLength >= markerLength * 2, selected.hasPrefix(marker), selected.hasSuffix(marker) {
            let inner = (selected as NSString).substring(
                with: NSRange(location: markerLength, length: selectedLength - 2 * markerLength))
            return TextEdit(
                range: sel, replacement: inner,
                selection: NSRange(location: sel.location, length: (inner as NSString).length))
        }
        let beforeStart = sel.location - markerLength
        let afterEnd = sel.location + sel.length
        if beforeStart >= 0, afterEnd + markerLength <= ns.length {
            let before = ns.substring(with: NSRange(location: beforeStart, length: markerLength))
            let after = ns.substring(with: NSRange(location: afterEnd, length: markerLength))
            if before == marker, after == marker {
                return TextEdit(
                    range: NSRange(location: beforeStart, length: sel.length + 2 * markerLength),
                    replacement: selected, selection: NSRange(location: beforeStart, length: selectedLength))
            }
        }
        return TextEdit(
            range: sel, replacement: marker + selected + marker,
            selection: NSRange(location: sel.location + markerLength, length: selectedLength))
    }

    // MARK: Clickable checkboxes

    /// Toggles the checkbox at the start of the line that contains the clicked character.
    public static func toggleCheckbox(at index: Int, in text: String) -> TextEdit? {
        let ns = text as NSString
        guard index >= 0, index < ns.length else { return nil }
        let lineRange = ns.lineRange(for: NSRange(location: index, length: 0))
        let line = ns.substring(with: lineRange)
        guard let marker = marker(ofLine: line), marker.kind == .checkbox else { return nil }
        let label = marker.checked ? uncheckedMarker : checkedMarker
        let markerStart = lineRange.location + marker.indentLength
        let range = NSRange(location: markerStart, length: marker.length)
        let suffixOffset = max(0, index - NSMaxRange(range))
        let caret = markerStart + (label as NSString).length + suffixOffset
        return TextEdit(range: range, replacement: label, selection: NSRange(location: caret, length: 0))
    }

    /// True when the character index sits on the checkbox marker of its line.
    public static func isCheckboxMarker(at index: Int, in text: String) -> Bool {
        let ns = text as NSString
        guard index >= 0, index < ns.length else { return false }
        let lineRange = ns.lineRange(for: NSRange(location: index, length: 0))
        let line = ns.substring(with: lineRange)
        guard let marker = marker(ofLine: line), marker.kind == .checkbox else { return false }
        let markerStart = lineRange.location + marker.indentLength
        return index >= markerStart && index < markerStart + marker.length
    }

    // MARK: Typing rules

    /// Called after typed text changed. When the line before the cursor ends in a shorthand
    /// marker (`- `, `* `, `[ ] `, `- [ ] ` …), converts it to the rendered marker for that indent.
    public static func typingConversion(in text: String, cursor: Int) -> TextEdit? {
        let ns = text as NSString
        guard cursor >= 0, cursor <= ns.length else { return nil }
        let lineRange = ns.lineRange(for: NSRange(location: cursor, length: 0))
        let before = ns.substring(with: NSRange(location: lineRange.location, length: cursor - lineRange.location))
        let leadingSpaces = before.prefix(while: { $0 == " " }).count
        let level = min(maxLevel, leadingSpaces / indentWidth)
        let rest = String(before.dropFirst(leadingSpaces))

        let bullet = markerText(kind: .bullet, level: level)
        let conversions: [(String, String)] = [
            ("- ", bullet), ("* ", bullet),
            ("[ ] ", uncheckedMarker), ("[] ", uncheckedMarker),
            ("- [ ] ", uncheckedMarker), ("* [ ] ", uncheckedMarker), ("• [ ] ", uncheckedMarker),
            ("[x] ", checkedMarker), ("[X] ", checkedMarker),
            ("- [x] ", checkedMarker), ("* [x] ", checkedMarker), ("• [x] ", checkedMarker),
        ]
        for (from, to) in conversions where rest == from {
            let replacement = indent(for: level) + to
            let range = NSRange(location: lineRange.location, length: cursor - lineRange.location)
            return TextEdit(
                range: range, replacement: replacement,
                selection: NSRange(location: lineRange.location + (replacement as NSString).length, length: 0))
        }
        return nil
    }

    /// Called on Return. Continues a bullet, numbered, checkbox or quote line at the same level;
    /// on an empty top-level item it removes the marker, and on an empty nested item it outdents it.
    public static func newlineContinuation(in text: String, cursor: Int) -> TextEdit? {
        let ns = text as NSString
        guard cursor >= 0, cursor <= ns.length else { return nil }
        let lineRange = ns.lineRange(for: NSRange(location: cursor, length: 0))
        let before = ns.substring(with: NSRange(location: lineRange.location, length: cursor - lineRange.location))
        guard let parsed = marker(ofLine: before) else { return nil }

        let after = ns.substring(with: NSRange(location: cursor, length: NSMaxRange(lineRange) - cursor))
        let content = (before as NSString).substring(from: min((before as NSString).length, parsed.indentLength + parsed.length))
        let isEmptyItem = content.trimmingCharacters(in: .whitespaces).isEmpty
            && after.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        if isEmptyItem {
            if parsed.level > 0 {
                // Return on an empty nested item moves it one level out first.
                return outdent(in: text, selection: NSRange(location: cursor, length: 0))
            }
            let length = min(parsed.indentLength + parsed.length, cursor - lineRange.location)
            return TextEdit(
                range: NSRange(location: lineRange.location, length: length), replacement: "",
                selection: NSRange(location: lineRange.location, length: 0))
        }

        let next: String
        switch parsed.kind {
        case .numbered:
            switch parsed.level {
            case 0:
                next = "\((parsed.number ?? parsed.sequence ?? 1) + 1). "
            case 1:
                next = markerText(
                    kind: .numbered, level: 1, number: parsed.number ?? 1,
                    sequence: (parsed.sequence ?? 1) + 1)
            default:
                next = markerText(kind: .numbered, level: 2, sequence: (parsed.sequence ?? 1) + 1)
            }
        case .checkbox:
            next = uncheckedMarker
        case .bullet:
            next = markerText(kind: .bullet, level: parsed.level)
        case .quote:
            next = "> "
        case .heading:
            return nil
        }
        let replacement = "\n" + indent(for: parsed.level) + next
        return TextEdit(
            range: NSRange(location: cursor, length: 0), replacement: replacement,
            selection: NSRange(location: cursor + (replacement as NSString).length, length: 0))
    }

    // MARK: Nesting (Tab / Shift-Tab)

    private static func prefixEdit(
        for marker: LineMarker, lineRange: NSRange, newPrefix: String, selection: NSRange
    ) -> TextEdit {
        let oldPrefixLength = marker.indentLength + marker.length
        let range = NSRange(location: lineRange.location, length: oldPrefixLength)
        let offsetAfterPrefix = max(0, selection.location - (lineRange.location + oldPrefixLength))
        let caret = lineRange.location + (newPrefix as NSString).length + offsetAfterPrefix
        return TextEdit(range: range, replacement: newPrefix, selection: NSRange(location: caret, length: selection.length))
    }

    /// Tab on a list item: nests it one level deeper and switches to that level's marker
    /// (`•` → `◦` → `▪`; `1.` → `1a.` → `i.`; checkboxes stay checkboxes). nil at the deepest level.
    public static func indent(in text: String, selection: NSRange) -> TextEdit? {
        let ns = text as NSString
        let sel = clampedSelection(selection, in: ns)
        let lineRange = ns.lineRange(for: NSRange(location: sel.location, length: 0))
        let line = ns.substring(with: lineRange)
        guard let existing = marker(ofLine: line), existing.isList, existing.level < maxLevel else { return nil }
        let newLevel = existing.level + 1
        let all = lines(of: text)
        let index = lineIndex(atLineStart: lineRange.location, in: text)

        let newMarker: String
        switch existing.kind {
        case .bullet:
            newMarker = markerText(kind: .bullet, level: newLevel)
        case .checkbox:
            newMarker = existing.checked ? checkedMarker : uncheckedMarker
        case .numbered:
            if newLevel == 1 {
                let major = parentNumber(in: all, before: index, fallback: existing.number ?? 1)
                let sequence = nextSequence(in: all, before: index, level: 1, number: major)
                newMarker = markerText(kind: .numbered, level: 1, number: major, sequence: sequence)
            } else {
                let sequence = nextSequence(in: all, before: index, level: 2, number: nil)
                newMarker = markerText(kind: .numbered, level: 2, sequence: sequence)
            }
        default:
            return nil
        }
        return prefixEdit(
            for: existing, lineRange: lineRange, newPrefix: indent(for: newLevel) + newMarker, selection: sel)
    }

    /// Shift-Tab (or Backspace right after the marker) on a nested item: moves it one level out
    /// and relabels it for that level (`1a.` → `2.`, `i.` → `1b.`, `◦` → `•`). nil at top level.
    public static func outdent(in text: String, selection: NSRange) -> TextEdit? {
        let ns = text as NSString
        let sel = clampedSelection(selection, in: ns)
        let lineRange = ns.lineRange(for: NSRange(location: sel.location, length: 0))
        let line = ns.substring(with: lineRange)
        guard let existing = marker(ofLine: line), existing.isList, existing.level > 0 else { return nil }
        let newLevel = existing.level - 1
        let all = lines(of: text)
        let index = lineIndex(atLineStart: lineRange.location, in: text)

        let newMarker: String
        switch existing.kind {
        case .bullet:
            newMarker = markerText(kind: .bullet, level: newLevel)
        case .checkbox:
            newMarker = existing.checked ? checkedMarker : uncheckedMarker
        case .numbered:
            if newLevel == 1 {
                let major = grandParentNumber(in: all, before: index, fallback: existing.number ?? 1)
                let sequence = nextSequence(in: all, before: index, level: 1, number: major)
                newMarker = markerText(kind: .numbered, level: 1, number: major, sequence: sequence)
            } else {
                newMarker = "\(nextTopLevelNumber(in: all, before: index)). "
            }
        default:
            return nil
        }
        return prefixEdit(
            for: existing, lineRange: lineRange, newPrefix: indent(for: newLevel) + newMarker, selection: sel)
    }

    /// Backspace right after an empty marker: removes a top-level marker, outdents a nested item.
    public static func removeMarkerBeforeCaret(in text: String, cursor: Int) -> TextEdit? {
        let ns = text as NSString
        guard cursor >= 0, cursor <= ns.length else { return nil }
        let lineRange = ns.lineRange(for: NSRange(location: cursor, length: 0))
        let before = ns.substring(with: NSRange(location: lineRange.location, length: cursor - lineRange.location))
        guard let parsed = marker(ofLine: before),
              parsed.indentLength + parsed.length == (before as NSString).length
        else { return nil }
        if parsed.level > 0 {
            return outdent(in: text, selection: NSRange(location: cursor, length: 0))
        }
        return TextEdit(
            range: NSRange(location: lineRange.location, length: (before as NSString).length),
            replacement: "", selection: NSRange(location: lineRange.location, length: 0))
    }
}
