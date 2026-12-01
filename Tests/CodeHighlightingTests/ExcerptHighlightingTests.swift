//
//  ExcerptHighlightingTests.swift
//  CodeHighlightingTests
//
//  Lines of a file coloured as they read in the whole file.
//
//  Created by David Sherlock on 12/1/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import AppKit
import CodeLanguage
import XCTest

@testable import CodeHighlighting

/// Plain text black, every token kind blue: a character is coloured or it is not.
private struct TwoColours: TokenColorProviding {
    func color(for kind: TokenKind) -> NSColor { .blue }
    var foreground: NSColor { .black }
}

/// Records the length of every storage it is asked to highlight, and the ranges.
private final class RecordingHighlighter: CodeHighlighter {
    var parses: [(length: Int, ranges: [NSRange])] = []
    func highlight(_ storage: NSTextStorage, in editedRange: NSRange) { highlight(storage, inRanges: [editedRange]) }
    func highlight(_ storage: NSTextStorage, inRanges ranges: [NSRange]) { parses.append((storage.length, ranges)) }
}

/// ``CodeHighlighter/highlightedLines(of:in:attributes:contextLimit:)``: a search hit and the
/// lines around it, coloured as the editor colours them.
@MainActor
final class ExcerptHighlightingTests: XCTestCase {
    private var highlighter: TreeSitterHighlighter!
    private var grammar: TreeSitterHighlighter.Grammar!

    override func setUp() async throws {
        try await super.setUp()
        try await MainActor.run {
            HighlightTheme.colors = TwoColours()
            grammar = try SourceGrammars.grammar(.php, highlights: ["tree-sitter-php/queries/highlights.scm"])
            TreeSitterHighlighter.installGrammarForTesting(grammar, for: .php)
            highlighter = try XCTUnwrap(TreeSitterHighlighter(language: .php))
        }
    }

    override func tearDown() async throws {
        await MainActor.run {
            TreeSitterHighlighter.forgetGrammarForTesting(.php)
            HighlightTheme.colors = DefaultTokenColors()
        }
        try await super.tearDown()
    }

    /// A PHP file: its opener, then `count` lines, each `return lineN();`.
    private func php(lines count: Int, newline: String = "\n") -> String {
        "<?php" + newline + (1...count).map { "return line\($0)();" }.joined(separator: newline) + newline
    }

    private let attributes: [NSAttributedString.Key: Any] = [.foregroundColor: NSColor.black]

    /// Whether any character of `line` wears a token colour.
    private func isColoured(_ line: NSAttributedString) -> Bool {
        var coloured = false
        line.enumerateAttribute(.foregroundColor, in: NSRange(location: 0, length: line.length)) { value, _, stop in
            if (value as? NSColor) != .black { coloured = true; stop.pointee = true }
        }
        return coloured
    }

    /// The reported bug: Find in Files showed a hit 300 lines into a PHP file as plain text,
    /// because the slice it highlighted had no `<?php`.
    func testAHitFarBelowThePHPOpenerIsColoured() {
        let excerpt = highlighter.highlightedLines(of: php(lines: 400), in: [290...310], attributes: attributes)
        XCTAssertEqual(excerpt.count, 1)
        XCTAssertEqual(excerpt[0].count, 21)
        XCTAssertEqual(excerpt[0][10].string, "return line300();")
        XCTAssertTrue(excerpt[0].allSatisfy(isColoured), "every line of the excerpt reads as PHP")
    }

    /// Several ranges of one file in one call: each comes back, each coloured.
    func testEveryRangeIsColoured() {
        let excerpt = highlighter.highlightedLines(of: php(lines: 400), in: [9...11, 199...201, 389...391], attributes: attributes)
        XCTAssertEqual(
            excerpt.map { $0.map(\.string) },
            [
                ["return line9();", "return line10();", "return line11();"],
                ["return line199();", "return line200();", "return line201();"],
                ["return line389();", "return line390();", "return line391();"],
            ])
        for (i, range) in excerpt.enumerated() {
            XCTAssertTrue(range.allSatisfy(isColoured), "range \(i) is coloured")
        }
    }

    /// The context before the first range is capped, so a hit deep in a huge file costs a bounded
    /// parse: with no context at all, the PHP slice loses its opener again.
    func testTheContextLimitBoundsWhatIsRead() {
        let text = php(lines: 400)
        let capped = highlighter.highlightedLines(of: text, in: [290...292], attributes: attributes, contextLimit: 0)
        XCTAssertFalse(capped[0].contains(where: isColoured), "no context: the slice reads as inline HTML")
        let generous = highlighter.highlightedLines(
            of: text, in: [290...292], attributes: attributes, contextLimit: (text as NSString).length)
        XCTAssertTrue(generous[0].allSatisfy(isColoured))
    }

    /// Lines split as `enumerateLines` splits them: CRLF terminators are not part of a line, and a
    /// range past the end keeps only the lines there are.
    func testLinesSplitAsFoundationSplitsThem() {
        let text = php(lines: 5, newline: "\r\n")
        var expected: [String] = []
        text.enumerateLines { line, _ in expected.append(line) }
        let excerpt = highlighter.highlightedLines(of: text, in: [4...10, 20...30], attributes: attributes)
        XCTAssertEqual(excerpt.map { $0.map(\.string) }, [Array(expected[4...]), []])
    }

    /// The line arithmetic: the context starts on a line boundary within the limit.
    func testContextStartsOnALineWithinTheLimit() {
        let ns = "aaaa\nbbbb\ncccc\ndddd\n" as NSString
        let spans = ExcerptLines.spans(of: ns, through: 3)
        XCTAssertEqual(ExcerptLines.contextStart(spans, before: 3, limit: 100), 0)
        XCTAssertEqual(ExcerptLines.contextStart(spans, before: 3, limit: 10), 5)
        XCTAssertEqual(ExcerptLines.contextStart(spans, before: 3, limit: 9), 10)
        XCTAssertEqual(ExcerptLines.contextStart(spans, before: 3, limit: 0), 15)
    }

    /// Ranges near each other share a parse; ranges far apart are parsed apart, so a file with a
    /// hit near its top and one near its end never parses everything between them.
    func testFarApartRangesAreParsedApart() {
        let text = (1...10_000).map { "line \($0)" }.joined(separator: "\n")
        let recorder = RecordingHighlighter()
        let excerpt = recorder.highlightedLines(
            of: text, in: [9...11, 19...21, 9_000...9_002], attributes: attributes, contextLimit: 1_000)
        XCTAssertEqual(
            excerpt.map { $0.map(\.string) },
            [
                ["line 10", "line 11", "line 12"], ["line 20", "line 21", "line 22"], ["line 9001", "line 9002", "line 9003"],
            ])
        XCTAssertEqual(recorder.parses.map(\.ranges.count), [2, 1])
        XCTAssertTrue(recorder.parses.allSatisfy { $0.length <= 2 * 1_000 + 40 }, "\(recorder.parses.map(\.length))")
    }

    /// A session parsed off the main thread colours lines anywhere in the file from that one
    /// parse: the preview steps through a file's hits without parsing it again.
    func testASessionColoursEveryRangeFromOneBackgroundParse() {
        let text = php(lines: 400)
        let session = HighlightSession(grammar: grammar)
        let parsed = expectation(description: "warm-up")
        session.warmUp(text: text) { parsed.fulfill() }
        wait(for: [parsed], timeout: 10)
        XCTAssertTrue(session.hasTree)
        let deep = session.highlightedLines(of: text, in: [290...310], attributes: attributes)
        let several = session.highlightedLines(of: text, in: [9...11, 389...391, 500...510], attributes: attributes)
        XCTAssertEqual(deep[0][10].string, "return line300();")
        XCTAssertTrue(deep[0].allSatisfy(isColoured), "a hit 300 lines down reads as PHP")
        XCTAssertEqual(
            several.map { $0.map(\.string) },
            [
                ["return line9();", "return line10();", "return line11();"],
                ["return line389();", "return line390();", "return line391();"], [],
            ])
        XCTAssertTrue(several.joined().allSatisfy(isColoured), "every range is coloured")
        XCTAssertEqual(session.fullParseCount, 1, "one parse, the background one")
    }
}
