import Foundation
import Testing
@testable import FocusPadKit

@Suite("Context editor rules")
struct MarkdownTextTests {
    // MARK: Parsing

    @Test("Recognizes flat markers at the start of a line")
    func flatMarkers() {
        #expect(MarkdownText.marker(ofLine: "• item") == LineMarker(length: 2, kind: .bullet))
        #expect(MarkdownText.marker(ofLine: "- item") == LineMarker(length: 2, kind: .bullet))
        #expect(MarkdownText.marker(ofLine: "* item") == LineMarker(length: 2, kind: .bullet))
        #expect(MarkdownText.marker(ofLine: "☐ todo") == LineMarker(length: 2, kind: .checkbox, checked: false))
        #expect(MarkdownText.marker(ofLine: "☑ done") == LineMarker(length: 2, kind: .checkbox, checked: true))
        #expect(MarkdownText.marker(ofLine: "[ ] todo") == LineMarker(length: 4, kind: .checkbox, checked: false))
        #expect(MarkdownText.marker(ofLine: "- [ ] todo") == LineMarker(length: 6, kind: .checkbox, checked: false))
        #expect(MarkdownText.marker(ofLine: "* [x] done") == LineMarker(length: 6, kind: .checkbox, checked: true))
        #expect(MarkdownText.marker(ofLine: "12. twelve") == LineMarker(length: 4, kind: .numbered, number: 12, sequence: 12))
        #expect(MarkdownText.marker(ofLine: "> quote") == LineMarker(length: 2, kind: .quote))
        #expect(MarkdownText.marker(ofLine: "# H1") == LineMarker(length: 2, kind: .heading(1)))
        #expect(MarkdownText.marker(ofLine: "## H2") == LineMarker(length: 3, kind: .heading(2)))
        #expect(MarkdownText.marker(ofLine: "### H3") == LineMarker(length: 4, kind: .heading(3)))
        #expect(MarkdownText.marker(ofLine: "plain") == nil)
        #expect(MarkdownText.marker(ofLine: "1.5 is a number") == nil)
        #expect(MarkdownText.marker(ofLine: "") == nil)
        #expect(MarkdownText.marker(ofLine: " # indented heading") == nil)
        #expect(MarkdownText.marker(ofLine: "  > indented quote") == nil)
    }

    @Test("Recognizes nested markers by level")
    func nestedMarkers() throws {
        let bullet1 = try #require(MarkdownText.marker(ofLine: "  ◦ sub point"))
        #expect(bullet1.kind == .bullet && bullet1.level == 1 && bullet1.indentLength == 2 && bullet1.length == 2)
        let bullet2 = try #require(MarkdownText.marker(ofLine: "    ▪ deep point"))
        #expect(bullet2.kind == .bullet && bullet2.level == 2 && bullet2.indentLength == 4)
        let dash = try #require(MarkdownText.marker(ofLine: "  - pasted dash"))
        #expect(dash.kind == .bullet && dash.level == 1)

        let sub = try #require(MarkdownText.marker(ofLine: "  1a. First sub point"))
        #expect(sub.kind == .numbered && sub.level == 1 && sub.number == 1 && sub.sequence == 1 && sub.length == 4)
        let subLater = try #require(MarkdownText.marker(ofLine: "  2b. Second major, second letter"))
        #expect(subLater.number == 2 && subLater.sequence == 2 && subLater.length == 4)
        let subDouble = try #require(MarkdownText.marker(ofLine: "  1aa. beyond z"))
        #expect(subDouble.sequence == 27 && subDouble.length == 5)

        let roman = try #require(MarkdownText.marker(ofLine: "    iv. Deep point"))
        #expect(roman.kind == .numbered && roman.level == 2 && roman.sequence == 4 && roman.length == 4 && roman.number == nil)
        #expect(MarkdownText.marker(ofLine: "    xyz. not a roman numeral") == nil)

        let checkbox = try #require(MarkdownText.marker(ofLine: "  ☑ nested done"))
        #expect(checkbox.kind == .checkbox && checkbox.level == 1 && checkbox.checked && checkbox.indentLength == 2)
        let plainIndented = try #require(MarkdownText.marker(ofLine: "  3. hand-indented number"))
        #expect(plainIndented.kind == .numbered && plainIndented.level == 1 && plainIndented.number == 3)
    }

    @Test("Number and letter labels")
    func labels() {
        #expect(MarkdownText.letterLabel(1) == "a")
        #expect(MarkdownText.letterLabel(2) == "b")
        #expect(MarkdownText.letterLabel(26) == "z")
        #expect(MarkdownText.letterLabel(27) == "aa")
        #expect(MarkdownText.letterLabel(28) == "ab")
        #expect(MarkdownText.letterNumber("a") == 1)
        #expect(MarkdownText.letterNumber("z") == 26)
        #expect(MarkdownText.letterNumber("aa") == 27)
        #expect(MarkdownText.letterNumber("1") == nil)
        #expect(MarkdownText.romanLabel(1) == "i")
        #expect(MarkdownText.romanLabel(4) == "iv")
        #expect(MarkdownText.romanLabel(9) == "ix")
        #expect(MarkdownText.romanLabel(14) == "xiv")
        #expect(MarkdownText.romanValue("iv") == 4)
        #expect(MarkdownText.romanValue("mix") == 1009)
        #expect(MarkdownText.romanValue("iiii") == nil)
        #expect(MarkdownText.numberLabel(level: 0, number: 3, sequence: 3) == "3.")
        #expect(MarkdownText.numberLabel(level: 1, number: 1, sequence: 2) == "1b.")
        #expect(MarkdownText.numberLabel(level: 2, number: nil, sequence: 3) == "iii.")
        #expect(MarkdownText.markerText(kind: .bullet, level: 0) == "• ")
        #expect(MarkdownText.markerText(kind: .bullet, level: 1) == "◦ ")
        #expect(MarkdownText.markerText(kind: .bullet, level: 2) == "▪ ")
        #expect(MarkdownText.markerText(kind: .numbered, level: 1, number: 2, sequence: 2) == "2b. ")
    }

    // MARK: Format bar: line prefixes

    @Test("Adding, replacing and removing a bullet prefix")
    func bulletPrefix() throws {
        let text = "hello world"
        let add = try #require(MarkdownText.toggleLinePrefix(.bullet, in: text, selection: NSRange(location: 11, length: 0)))
        #expect(add.applying(to: text) == "• hello world")
        #expect(add.selection == NSRange(location: 13, length: 0))

        let remove = try #require(MarkdownText.toggleLinePrefix(.bullet, in: "• hello", selection: NSRange(location: 4, length: 0)))
        #expect(remove.applying(to: "• hello") == "hello")
        #expect(remove.selection == NSRange(location: 2, length: 0))

        let swap = try #require(MarkdownText.toggleLinePrefix(.checkbox, in: "• hello", selection: NSRange(location: 7, length: 0)))
        #expect(swap.applying(to: "• hello") == "☐ hello")
        #expect(swap.selection == NSRange(location: 7, length: 0))

        let dashRemoved = try #require(MarkdownText.toggleLinePrefix(.bullet, in: "- hello", selection: NSRange(location: 7, length: 0)))
        #expect(dashRemoved.applying(to: "- hello") == "hello")
    }

    @Test("Prefix applies to the line holding the selection, not other lines")
    func prefixSecondLine() throws {
        let text = "first\nsecond\nthird"
        let edit = try #require(MarkdownText.toggleLinePrefix(.numbered, in: text, selection: NSRange(location: 8, length: 0)))
        #expect(edit.applying(to: text) == "first\n1. second\nthird")
        #expect(edit.selection == NSRange(location: 11, length: 0))
    }

    @Test("Numbering continues from the siblings above")
    func numberingContinues() throws {
        let text = "1. First\nsecond"
        let second = try #require(MarkdownText.toggleLinePrefix(.numbered, in: text, selection: NSRange(location: 12, length: 0)))
        #expect(second.applying(to: text) == "1. First\n2. second")

        // Numbered at level 1 under "1. First": the first child becomes 1a.
        let nested = "1. First\n  ◦ child"
        let child = try #require(MarkdownText.toggleLinePrefix(.numbered, in: nested, selection: NSRange(location: 12, length: 0)))
        #expect(child.applying(to: nested) == "1. First\n  1a. child")

        // The next child letter after "1a." is "1b."; a different parent restarts at "a".
        let two = "1. First\n  1a. child\n  ◦ next"
        let b = try #require(MarkdownText.toggleLinePrefix(.numbered, in: two, selection: NSRange(location: two.utf16.count - 1, length: 0)))
        #expect(b.applying(to: two) == "1. First\n  1a. child\n  1b. next")
        let otherParent = "1. First\n  1a. child\n2. Second\n  ◦ next"
        let a = try #require(MarkdownText.toggleLinePrefix(.numbered, in: otherParent, selection: NSRange(location: otherParent.utf16.count - 1, length: 0)))
        #expect(a.applying(to: otherParent) == "1. First\n  1a. child\n2. Second\n  2a. next")

        // Toggling the same kind on an indented item removes the marker and its indent.
        let remove = try #require(MarkdownText.toggleLinePrefix(.bullet, in: "• top\n  ◦ child", selection: NSRange(location: 10, length: 0)))
        #expect(remove.applying(to: "• top\n  ◦ child") == "• top\nchild")
    }

    @Test("Checkbox prefix ignores whether it is checked")
    func checkboxChecked() throws {
        let text = "☑ done"
        let edit = try #require(MarkdownText.toggleLinePrefix(.checkbox, in: text, selection: NSRange(location: 3, length: 0)))
        #expect(edit.applying(to: text) == "done")
    }

    @Test("Bullets use a different glyph at each level")
    func bulletGlyphsByLevel() throws {
        let text = "  hello"
        let edit = try #require(MarkdownText.toggleLinePrefix(.bullet, in: text, selection: NSRange(location: 7, length: 0)))
        #expect(edit.applying(to: text) == "  ◦ hello")
        let deep = try #require(MarkdownText.toggleLinePrefix(.bullet, in: "    hello", selection: NSRange(location: 9, length: 0)))
        #expect(deep.applying(to: "    hello") == "    ▪ hello")
    }

    @Test("Heading cycles H1, H2, H3, body")
    func headingCycle() {
        var text = "Title"
        var caret = 5
        var seen: [String] = []
        for _ in 0..<4 {
            let edit = MarkdownText.cycleHeading(in: text, selection: NSRange(location: caret, length: 0))!
            text = edit.applying(to: text)
            caret = edit.selection.location
            seen.append(text)
        }
        #expect(seen == ["# Title", "## Title", "### Title", "Title"])
        #expect(caret == 5)
    }

    @Test("Heading replaces a list marker and its indent")
    func headingReplacesMarker() throws {
        let fromCheckbox = try #require(MarkdownText.cycleHeading(in: "☐ task", selection: NSRange(location: 2, length: 0)))
        #expect(fromCheckbox.applying(to: "☐ task") == "# task")
        #expect(fromCheckbox.selection == NSRange(location: 2, length: 0))

        let fromNested = try #require(MarkdownText.cycleHeading(in: "  1a. task", selection: NSRange(location: 6, length: 0)))
        #expect(fromNested.applying(to: "  1a. task") == "# task")

        let next = try #require(MarkdownText.cycleHeading(in: "# task", selection: NSRange(location: 2, length: 0)))
        #expect(next.applying(to: "# task") == "## task")
        #expect(next.selection == NSRange(location: 3, length: 0))
    }

    // MARK: Inline styles

    @Test("Inline markers wrap, unwrap inside and around the selection")
    func inline() {
        let text = "make this bold"
        let wrap = MarkdownText.toggleInline("**", in: text, selection: NSRange(location: 10, length: 4))!
        #expect(wrap.applying(to: text) == "make this **bold**")
        #expect(wrap.selection == NSRange(location: 12, length: 4))

        let inner = "see **bold** here"
        let unwrap = MarkdownText.toggleInline("**", in: inner, selection: NSRange(location: 4, length: 8))!
        #expect(unwrap.applying(to: inner) == "see bold here")
        #expect(unwrap.selection == NSRange(location: 4, length: 4))

        let outside = MarkdownText.toggleInline("**", in: inner, selection: NSRange(location: 6, length: 4))!
        #expect(outside.applying(to: inner) == "see bold here")
        #expect(outside.selection == NSRange(location: 4, length: 4))

        let empty = MarkdownText.toggleInline("*", in: "ab", selection: NSRange(location: 1, length: 0))!
        #expect(empty.applying(to: "ab") == "a**b")
        #expect(empty.selection == NSRange(location: 2, length: 0))
    }

    @Test("Wrapping applies distinct markers: italic, strikethrough, code")
    func inlineVariants() {
        for marker in ["*", "~~", "`"] {
            let edit = MarkdownText.toggleInline(marker, in: "word", selection: NSRange(location: 0, length: 4))!
            #expect(edit.applying(to: "word") == marker + "word" + marker)
        }
    }

    // MARK: Checkboxes

    @Test("Clicking a checkbox toggles it and keeps the caret on that line")
    func toggleCheckbox() throws {
        let text = "☐ Verify after a long idle.\nsecond"
        let edit = try #require(MarkdownText.toggleCheckbox(at: 0, in: text))
        let new = edit.applying(to: text)
        #expect(new == "☑ Verify after a long idle.\nsecond")
        #expect(edit.selection.location == 2)

        let back = try #require(MarkdownText.toggleCheckbox(at: 0, in: new))
        #expect(back.applying(to: new) == text)

        let legacy = try #require(MarkdownText.toggleCheckbox(at: 0, in: "[ ] legacy"))
        #expect(legacy.applying(to: "[ ] legacy") == "☑ legacy")

        // Pasted Markdown checklists ("- [ ] ", "* [x] ") render and toggle like the rendered markers.
        let pasted = try #require(MarkdownText.toggleCheckbox(at: 0, in: "- [ ] pasted"))
        #expect(pasted.applying(to: "- [ ] pasted") == "☑ pasted")
        let pastedDone = try #require(MarkdownText.toggleCheckbox(at: 0, in: "* [x] pasted"))
        #expect(pastedDone.applying(to: "* [x] pasted") == "☐ pasted")
    }

    @Test("Checkboxes toggle at nested levels")
    func nestedCheckbox() throws {
        let text = "• top\n  ☐ nested\n    ☑ deep"
        let nested = try #require(MarkdownText.toggleCheckbox(at: 8, in: text))
        #expect(nested.applying(to: text) == "• top\n  ☑ nested\n    ☑ deep")
        #expect(nested.selection.location == 10)

        let deep = try #require(MarkdownText.toggleCheckbox(at: 21, in: text))
        #expect(deep.applying(to: text) == "• top\n  ☐ nested\n    ☐ deep")
        #expect(deep.selection.location == 23)

        #expect(MarkdownText.toggleCheckbox(at: 2, in: text) == nil)
    }

    @Test("Only the checkbox character is clickable")
    func checkboxHit() {
        #expect(MarkdownText.isCheckboxMarker(at: 0, in: "☐ item"))
        #expect(MarkdownText.isCheckboxMarker(at: 2, in: "  ☐ nested"))
        #expect(!MarkdownText.isCheckboxMarker(at: 0, in: "  ☐ nested"))
        #expect(!MarkdownText.isCheckboxMarker(at: 2, in: "☐ item"))
        #expect(!MarkdownText.isCheckboxMarker(at: 0, in: "• item"))
        #expect(MarkdownText.isCheckboxMarker(at: 4, in: "abc\n☑ done"))
        // Every character of a multi-character marker (including pasted "- [ ] ") is clickable.
        #expect(MarkdownText.isCheckboxMarker(at: 1, in: "☐ item"))
        #expect(MarkdownText.isCheckboxMarker(at: 2, in: "- [ ] todo"))
        #expect(MarkdownText.isCheckboxMarker(at: 5, in: "- [ ] todo"))
        #expect(!MarkdownText.isCheckboxMarker(at: 6, in: "- [ ] todo"))
    }

    // MARK: Typing

    @Test("Typing shorthands converts to rendered markers at the line's level")
    func typingConversion() {
        let flat: [(String, String)] = [
            ("- ", "• "), ("* ", "• "),
            ("[ ] ", "☐ "), ("- [ ] ", "☐ "), ("* [ ] ", "☐ "), ("• [ ] ", "☐ "),
            ("[x] ", "☑ "), ("- [x] ", "☑ "), ("• [x] ", "☑ "),
        ]
        for (typed, expected) in flat {
            let edit = MarkdownText.typingConversion(in: typed, cursor: (typed as NSString).length)
            #expect(edit?.applying(to: typed) == expected, "typing \(typed)")
            #expect(edit?.selection.location == (expected as NSString).length)
        }
        // Nested lines get the marker for their level.
        #expect(MarkdownText.typingConversion(in: "  - ", cursor: 4)?.applying(to: "  - ") == "  ◦ ")
        #expect(MarkdownText.typingConversion(in: "    * ", cursor: 6)?.applying(to: "    * ") == "    ▪ ")
        #expect(MarkdownText.typingConversion(in: "  [ ] ", cursor: 6)?.applying(to: "  [ ] ") == "  ☐ ")
        #expect(MarkdownText.typingConversion(in: "    [x] ", cursor: 8)?.applying(to: "    [x] ") == "    ☑ ")

        // Normal prose and numbered items stay as typed.
        #expect(MarkdownText.typingConversion(in: "1. ", cursor: 3) == nil)
        #expect(MarkdownText.typingConversion(in: "hello ", cursor: 6) == nil)
        // Conversion works on a later line too.
        let text = "first\n- "
        let edit = MarkdownText.typingConversion(in: text, cursor: 8)
        #expect(edit?.applying(to: text) == "first\n• ")
        #expect(edit?.selection == NSRange(location: 8, length: 0))
    }

    @Test("Return continues lists at the same level")
    func newlineContinues() {
        let bullet = MarkdownText.newlineContinuation(in: "• one", cursor: 5)!
        #expect(bullet.applying(to: "• one") == "• one\n• ")
        #expect(bullet.selection == NSRange(location: 8, length: 0))

        let numbered = MarkdownText.newlineContinuation(in: "3. three", cursor: 8)!
        #expect(numbered.applying(to: "3. three") == "3. three\n4. ")

        let checkbox = MarkdownText.newlineContinuation(in: "☑ done", cursor: 6)!
        #expect(checkbox.applying(to: "☑ done") == "☑ done\n☐ ")

        let quote = MarkdownText.newlineContinuation(in: "> quoted", cursor: 8)!
        #expect(quote.applying(to: "> quoted") == "> quoted\n> ")

        #expect(MarkdownText.newlineContinuation(in: "# Heading", cursor: 9) == nil)
        #expect(MarkdownText.newlineContinuation(in: "plain", cursor: 5) == nil)
        let pastedCheckbox = MarkdownText.newlineContinuation(in: "- [ ] task", cursor: 10)!
        #expect(pastedCheckbox.applying(to: "- [ ] task") == "- [ ] task\n☐ ")

        let middle = MarkdownText.newlineContinuation(in: "• onetwo", cursor: 5)!
        #expect(middle.applying(to: "• onetwo") == "• one\n• two")
    }

    @Test("Return on nested items continues the sub-sequence")
    func newlineNested() {
        // Hollow bullets continue as hollow bullets; square bullets as square bullets.
        let secondLevel = "• top\n  ◦ one"
        let hollow = MarkdownText.newlineContinuation(in: secondLevel, cursor: secondLevel.utf16.count)!
        #expect(hollow.applying(to: secondLevel) == "• top\n  ◦ one\n  ◦ ")
        #expect(hollow.selection == NSRange(location: 18, length: 0))

        let thirdLevel = "• top\n  ◦ one\n    ▪ one"
        let square = MarkdownText.newlineContinuation(in: thirdLevel, cursor: thirdLevel.utf16.count)!
        #expect(square.applying(to: thirdLevel) == "• top\n  ◦ one\n    ▪ one\n    ▪ ")

        let nestedCheck = "  ☑ done"
        let checkbox = MarkdownText.newlineContinuation(in: nestedCheck, cursor: 8)!
        #expect(checkbox.applying(to: nestedCheck) == "  ☑ done\n  ☐ ")

        // 1a → 1b → 1c … and 1z → 1aa.
        let letter = "  1a. one"
        let nextLetter = MarkdownText.newlineContinuation(in: letter, cursor: 9)!
        #expect(nextLetter.applying(to: letter) == "  1a. one\n  1b. ")
        let z = MarkdownText.newlineContinuation(in: "  1z. last", cursor: 10)!
        #expect(z.applying(to: "  1z. last") == "  1z. last\n  1aa. ")
        let otherMajorText = "  2c. third"
        let otherMajor = MarkdownText.newlineContinuation(in: otherMajorText, cursor: otherMajorText.utf16.count)!
        #expect(otherMajor.applying(to: otherMajorText) == "  2c. third\n  2d. ")

        // Roman numerals advance: i → ii, iv → v.
        let romanText = "    i. deep"
        let roman = MarkdownText.newlineContinuation(in: romanText, cursor: romanText.utf16.count)!
        #expect(roman.applying(to: romanText) == "    i. deep\n    ii. ")
        let fourText = "    iv. four"
        let four = MarkdownText.newlineContinuation(in: fourText, cursor: fourText.utf16.count)!
        #expect(four.applying(to: fourText) == "    iv. four\n    v. ")
    }

    @Test("Return on an empty nested item moves it one level out")
    func newlineOutdentsEmptyNestedItem() {
        // 1a. (empty) under "1. First" → becomes the next top-level item "2. ".
        let text = "1. First\n  1a. "
        let edit = MarkdownText.newlineContinuation(in: text, cursor: text.utf16.count)!
        #expect(edit.applying(to: text) == "1. First\n2. ")
        #expect(edit.selection == NSRange(location: 12, length: 0))

        // i. (empty) under "1a. Sub" → becomes "1b. ".
        let deep = "1. First\n  1a. Sub\n    i. "
        let out = MarkdownText.newlineContinuation(in: deep, cursor: deep.utf16.count)!
        #expect(out.applying(to: deep) == "1. First\n  1a. Sub\n  1b. ")

        // ◦ (empty) becomes the top-level bullet again.
        let bullet = "• top\n  ◦ "
        let top = MarkdownText.newlineContinuation(in: bullet, cursor: bullet.utf16.count)!
        #expect(top.applying(to: bullet) == "• top\n• ")
    }

    @Test("Return on an empty item ends the list without adding a line")
    func newlineEndsList() {
        let bullet = MarkdownText.newlineContinuation(in: "• one\n• ", cursor: 8)!
        #expect(bullet.applying(to: "• one\n• ") == "• one\n")
        #expect(bullet.selection == NSRange(location: 6, length: 0))

        let checkbox = MarkdownText.newlineContinuation(in: "☐ ", cursor: 2)!
        #expect(checkbox.applying(to: "☐ ") == "")

        let numbered = MarkdownText.newlineContinuation(in: "1. ", cursor: 3)!
        #expect(numbered.applying(to: "1. ") == "")
    }

    // MARK: Nesting

    @Test("Tab nests bullets and switches the glyph per level")
    func indentBullets() throws {
        let text = "• one\n• two"
        let selection = NSRange(location: 11, length: 0) // on "• two"
        let first = try #require(MarkdownText.indent(in: text, selection: selection))
        let level1 = first.applying(to: text)
        #expect(level1 == "• one\n  ◦ two")
        #expect(first.selection == NSRange(location: 13, length: 0))

        let second = try #require(MarkdownText.indent(in: level1, selection: first.selection))
        let level2 = second.applying(to: level1)
        #expect(level2 == "• one\n    ▪ two")
        #expect(MarkdownText.indent(in: level2, selection: second.selection) == nil)
    }

    @Test("Tab nests numbered items as 1a, then as roman numerals")
    func indentNumbers() throws {
        let text = "1. First\n2. Second"
        let one = try #require(MarkdownText.indent(in: text, selection: NSRange(location: 15, length: 0)))
        let nested = one.applying(to: text)
        #expect(nested == "1. First\n  1a. Second")
        #expect(one.selection == NSRange(location: 18, length: 0))

        // A second Tab on the same line turns the child into the first roman numeral.
        let two = try #require(MarkdownText.indent(in: nested, selection: one.selection))
        #expect(two.applying(to: nested) == "1. First\n    i. Second")
        #expect(MarkdownText.indent(in: "1. First\n    i. Second", selection: two.selection) == nil)

        // Enter after 1a gives 1b.
        let continued = MarkdownText.newlineContinuation(in: nested, cursor: nested.utf16.count)!
        #expect(continued.applying(to: nested) == "1. First\n  1a. Second\n  1b. ")
    }

    @Test("Tab picks the child label from the siblings above")
    func indentSequences() throws {
        // A child under "2. Second" starts at 2a.
        let text = "1. First\n2. Second\n3. Third"
        let edit = try #require(MarkdownText.indent(in: text, selection: NSRange(location: 25, length: 0)))
        #expect(edit.applying(to: text) == "1. First\n2. Second\n  2a. Third")

        // A child after an existing child of the same parent becomes the next letter;
        // children of the previous sibling (level 2) are skipped.
        let withChild = "1. First\n  1a. child\n    i. deep\n2. Second"
        let next = try #require(MarkdownText.indent(in: withChild, selection: NSRange(location: withChild.utf16.count - 1, length: 0)))
        #expect(next.applying(to: withChild) == "1. First\n  1a. child\n    i. deep\n  1b. Second")

        // A second child of "1." after 1a becomes 1b; a child of "2." restarts at 2a.
        let twoFamilies = "1. First\n  1a. child\n  1b. child\n2. Second\n3. Third"
        let underTwo = try #require(MarkdownText.indent(in: twoFamilies, selection: NSRange(location: twoFamilies.utf16.count - 1, length: 0)))
        #expect(underTwo.applying(to: twoFamilies) == "1. First\n  1a. child\n  1b. child\n2. Second\n  2a. Third")

        // Nested roman numerals count within their level: i, then ii.
        let romans = "1. First\n  1a. child\n    i. deep\n  1b. child"
        let nextRoman = try #require(MarkdownText.indent(in: romans, selection: NSRange(location: romans.utf16.count - 1, length: 0)))
        #expect(nextRoman.applying(to: romans) == "1. First\n  1a. child\n    i. deep\n    ii. child")
    }

    @Test("Shift-Tab moves nested items one level out and relabels them")
    func outdent() throws {
        let bullets = "• one\n  ◦ two"
        let toBullet = try #require(MarkdownText.outdent(in: bullets, selection: NSRange(location: 10, length: 0)))
        #expect(toBullet.applying(to: bullets) == "• one\n• two")

        let deepBullet = "    ▪ deep"
        let toHollow = try #require(MarkdownText.outdent(in: deepBullet, selection: NSRange(location: 8, length: 0)))
        #expect(toHollow.applying(to: deepBullet) == "  ◦ deep")

        let sub = "1. First\n  1a. Sub"
        let toTop = try #require(MarkdownText.outdent(in: sub, selection: NSRange(location: 12, length: 0)))
        #expect(toTop.applying(to: sub) == "1. First\n2. Sub")
        #expect(toTop.selection == NSRange(location: 12, length: 0))

        let roman = "1. First\n  1a. Sub\n    i. Deep"
        let toLetter = try #require(MarkdownText.outdent(in: roman, selection: NSRange(location: 25, length: 0)))
        #expect(toLetter.applying(to: roman) == "1. First\n  1a. Sub\n  1b. Deep")

        let checkbox = "  ☑ nested"
        let top = try #require(MarkdownText.outdent(in: checkbox, selection: NSRange(location: 6, length: 0)))
        #expect(top.applying(to: checkbox) == "☑ nested")

        #expect(MarkdownText.outdent(in: "• top", selection: NSRange(location: 3, length: 0)) == nil)
    }

    @Test("Tab and Shift-Tab ignore non-list lines and headings")
    func nestingIgnoresNonListLines() {
        #expect(MarkdownText.indent(in: "plain", selection: NSRange(location: 2, length: 0)) == nil)
        #expect(MarkdownText.indent(in: "# Heading", selection: NSRange(location: 3, length: 0)) == nil)
        #expect(MarkdownText.indent(in: "> quote", selection: NSRange(location: 3, length: 0)) == nil)
        #expect(MarkdownText.outdent(in: "# Heading", selection: NSRange(location: 3, length: 0)) == nil)
    }

    @Test("Backspace after an empty marker removes it, or outdents a nested item")
    func backspaceMarker() throws {
        let top = try #require(MarkdownText.removeMarkerBeforeCaret(in: "• ", cursor: 2))
        #expect(top.applying(to: "• ") == "")

        // At the top level the marker is removed even when text follows.
        let afterMarker = try #require(MarkdownText.removeMarkerBeforeCaret(in: "• it", cursor: 2))
        #expect(afterMarker.applying(to: "• it") == "it")

        // Nested: Backspace moves the item one level out instead of deleting the marker.
        let nested = try #require(MarkdownText.removeMarkerBeforeCaret(in: "  ◦ item", cursor: 4))
        #expect(nested.applying(to: "  ◦ item") == "• item")
        #expect(nested.selection == NSRange(location: 2, length: 0))

        let nestedNumber = try #require(MarkdownText.removeMarkerBeforeCaret(in: "  1a. sub", cursor: 6))
        #expect(nestedNumber.applying(to: "  1a. sub") == "1. sub")

        #expect(MarkdownText.removeMarkerBeforeCaret(in: "text", cursor: 4) == nil)
        #expect(MarkdownText.removeMarkerBeforeCaret(in: "  ◦ text", cursor: 5) == nil)
    }
}
