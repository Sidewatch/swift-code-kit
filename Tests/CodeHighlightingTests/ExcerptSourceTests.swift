//
//  ExcerptSourceTests.swift
//  CodeHighlightingTests
//
//  A file kept to show many excerpts of: copied and indexed once, coloured as the session colours it.
//
//  Created by David Sherlock on 12/11/26.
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

/// Records the length of every storage it is asked to highlight, and colours nothing.
private final class RecordingHighlighter: CodeHighlighter {
    var parses: [Int] = []
    func highlight(_ storage: NSTextStorage, in editedRange: NSRange) { highlight(storage, inRanges: [editedRange]) }
    func highlight(_ storage: NSTextStorage, inRanges ranges: [NSRange]) { parses.append(storage.length) }
}

/// ``ExcerptSource`` and ``ExcerptLineIndex``.
@MainActor
final class ExcerptSourceTests: XCTestCase {
    private var grammar: TreeSitterHighlighter.Grammar!
    private var stateless: TreeSitterHighlighter!

    override func setUp() async throws {
        try await super.setUp()
        try await MainActor.run {
            HighlightTheme.colors = TwoColours()
            grammar = try SourceGrammars.grammar(.php, highlights: ["tree-sitter-php/queries/highlights.scm"])
            TreeSitterHighlighter.installGrammarForTesting(grammar, for: .php)
            stateless = try XCTUnwrap(TreeSitterHighlighter(language: .php))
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

    private func isColoured(_ line: NSAttributedString, plain: NSColor = .black) -> Bool {
        var coloured = false
        line.enumerateAttribute(.foregroundColor, in: NSRange(location: 0, length: line.length)) { value, _, stop in
            if (value as? NSColor) != plain { coloured = true; stop.pointee = true }
        }
        return coloured
    }

    /// A session with `text` parsed, as a host parses it: off the main thread.
    private func parsed(_ text: String) -> HighlightSession {
        let session = HighlightSession(grammar: grammar)
        let done = expectation(description: "warm-up")
        session.warmUp(text: text) { done.fulfill() }
        wait(for: [done], timeout: 10)
        return session
    }

    private func source(_ text: String, session: HighlightSession?, fallback: (any CodeHighlighter)? = nil, contextLimit: Int = 262_144)
        -> ExcerptSource
    {
        ExcerptSource(
            text: text, index: ExcerptLineIndex(text: text), session: session, fallback: fallback ?? stateless, attributes: attributes,
            contextLimit: contextLimit)
    }

    // MARK: - The line index

    func testTheIndexCountsLinesAsFoundationDoes() {
        for text in ["", "a", "a\n", "a\nb", "a\r\nb\r\n", "a\rb", "a\u{2028}b", "\n\n", "é\n日本\n", php(lines: 40, newline: "\r\n")] {
            var expected: [String] = []
            text.enumerateLines { line, _ in expected.append(line) }
            let index = ExcerptLineIndex(text: text)
            XCTAssertEqual(index.count, expected.count, text.debugDescription)
            XCTAssertEqual(
                (0..<index.count).map { index.length(ofLine: $0) }, expected.map { ($0 as NSString).length }, text.debugDescription)
        }
        XCTAssertEqual(ExcerptLineIndex(text: "a\nbc").length(ofLine: 2), 0, "a line there is not")
        XCTAssertEqual(ExcerptLineIndex(text: "a\nbc").length(ofLine: -1), 0)
    }

    // MARK: - From the session's tree

    /// Every excerpt is what the session itself gives for those lines: the text and every colour.
    func testItsLinesAreTheSessionsOwn() {
        let text = php(lines: 400)
        let session = parsed(text)
        let kept = source(text, session: session)
        for range in [0...5, 290...310, 100...100, 395...400] {
            let own = session.highlightedLines(of: text, in: [range], attributes: attributes)[0]
            let lines = kept.lines(range)
            XCTAssertEqual(lines.map(\.string), own.map(\.string), "\(range)")
            XCTAssertTrue(zip(lines, own).allSatisfy { $0.isEqual(to: $1) }, "\(range): the same colours")
        }
        XCTAssertEqual(kept.lines(290...310)[10].string, "return line300();")
        XCTAssertTrue(kept.lines(290...310).allSatisfy { isColoured($0) }, "a hit 300 lines below the opener reads as PHP")
        XCTAssertTrue(kept.readsFromTree)
    }

    /// The point of keeping a source: the text is copied once, and never parsed again.
    func testTheTextIsCopiedOnceHoweverManyExcerpts() {
        let text = php(lines: 400)
        let session = parsed(text)
        let kept = source(text, session: session)
        XCTAssertEqual(kept.copies, 0, "nothing is copied until a line is asked for")
        for start in stride(from: 0, to: 400, by: 40) { _ = kept.lines(start...(start + 39)) }
        XCTAssertEqual(kept.copies, 1)
        XCTAssertEqual(session.fullParseCount, 1, "one parse, the background one")
        XCTAssertEqual(kept.lineCount, 401)
    }

    func testLinesTheFileDoesNotHaveAreLeftOut() {
        let text = php(lines: 10)
        let kept = source(text, session: parsed(text))
        XCTAssertEqual(kept.lines(9...50).map(\.string), ["return line9();", "return line10();"])
        XCTAssertEqual(kept.lines(-3...1).map(\.string), ["<?php", "return line1();"])
        XCTAssertEqual(kept.lines(11...20), [])
        XCTAssertEqual(source("", session: nil).lines(0...0), [], "an empty file has no line")
    }

    /// Another font or theme: lines asked for afterwards start from the new attributes (a font here, which no
    /// highlight pass touches) and are coloured afresh.
    func testNewAttributesStartTheCopyAgain() {
        let text = php(lines: 20)
        let kept = source(text, session: parsed(text))
        let larger = NSFont.monospacedSystemFont(ofSize: 20, weight: .regular)
        XCTAssertNotEqual(kept.lines(5...5)[0].attribute(.font, at: 0, effectiveRange: nil) as? NSFont, larger)
        kept.restart(attributes: [.foregroundColor: NSColor.black, .font: larger])
        let line = kept.lines(5...5)[0]
        var whole = NSRange()
        XCTAssertEqual(
            line.attribute(.font, at: 0, longestEffectiveRange: &whole, in: NSRange(location: 0, length: line.length)) as? NSFont, larger)
        XCTAssertEqual(whole.length, line.length, "every character of the line")
        XCTAssertTrue(isColoured(line), "and its tokens are coloured over them")
        XCTAssertEqual(kept.copies, 2)
    }

    // MARK: - Without a tree

    /// A language with no grammar: the fallback colours the lines, and no copy of the whole text is made.
    // MARK: - Plain lines

    /// Before the tree is there, plain lines are the file's own text and cost no highlighting at all.
    func testPlainLinesAskNothingOfTheHighlighters() {
        let text = php(lines: 40, newline: "\r\n")
        let fallback = RecordingHighlighter()
        let session = HighlightSession(grammar: grammar)
        let lines = source(text, session: session, fallback: fallback).plainLines(0...2)
        XCTAssertEqual(lines.map(\.string), ["<?php", "return line1();", "return line2();"])
        XCTAssertFalse(lines.contains(where: { isColoured($0) }))
        XCTAssertEqual(lines[1].attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor, .black, "the base attributes")
        XCTAssertTrue(fallback.parses.isEmpty, "the fallback was asked for nothing")
        XCTAssertFalse(session.hasTree, "and nothing was parsed")
    }

    /// Plain lines stay plain when the same lines have been coloured, and share the one copy of the text.
    func testPlainLinesStayPlainOnceTheirLinesAreColoured() {
        let text = php(lines: 40)
        let source = source(text, session: parsed(text))
        XCTAssertTrue(source.lines(1...3).allSatisfy { isColoured($0) })
        let plain = source.plainLines(1...3)
        XCTAssertEqual(plain.map(\.string), ["return line1();", "return line2();", "return line3();"])
        XCTAssertFalse(plain.contains(where: { isColoured($0) }))
        XCTAssertEqual(source.copies, 1)
    }

    func testPlainLinesTheFileDoesNotHaveAreLeftOut() {
        let text = php(lines: 40)
        let source = source(text, session: nil)
        XCTAssertEqual(source.plainLines(39...60).map(\.string), ["return line39();", "return line40();"])
        XCTAssertTrue(source.plainLines(41...60).isEmpty)
    }

    func testWithNoSessionTheFallbackColoursTheLines() {
        let text = php(lines: 400)
        let kept = source(text, session: nil)
        let lines = kept.lines(290...310)
        XCTAssertEqual(lines[10].string, "return line300();")
        XCTAssertTrue(lines.allSatisfy { isColoured($0) }, "read with the text before them")
        XCTAssertEqual(kept.copies, 0)
        XCTAssertFalse(kept.readsFromTree)
    }

    /// The fallback reads a bounded stretch before the lines, not the file from its top.
    func testTheFallbackReadsABoundedContext() {
        let text = (1...10_000).map { "line \($0)" }.joined(separator: "\n")
        let recorder = RecordingHighlighter()
        let kept = source(text, session: nil, fallback: recorder, contextLimit: 1_000)
        XCTAssertEqual(kept.lines(9_000...9_002).map(\.string), ["line 9001", "line 9002", "line 9003"])
        XCTAssertEqual(recorder.parses.count, 1)
        XCTAssertLessThanOrEqual(recorder.parses[0], 1_000 + 40)
    }

    /// A session whose parse has not landed is not parsed here, on the main thread: the fallback colours the
    /// lines until the tree is in, and the tree colours them from then on.
    func testASessionNotYetParsedIsNeverParsedHere() {
        let text = php(lines: 400)
        let session = HighlightSession(grammar: grammar)
        let recorder = RecordingHighlighter()
        let kept = source(text, session: session, fallback: recorder)
        XCTAssertFalse(kept.readsFromTree)
        XCTAssertEqual(kept.lines(290...292).map(\.string), ["return line290();", "return line291();", "return line292();"])
        XCTAssertEqual(recorder.parses.count, 1, "the fallback was asked")
        XCTAssertFalse(session.hasTree)
        XCTAssertEqual(session.fullParseCount, 0, "and the session parsed nothing")
        let done = expectation(description: "warm-up")
        session.warmUp(text: text) { done.fulfill() }
        wait(for: [done], timeout: 10)
        XCTAssertTrue(kept.readsFromTree)
        XCTAssertTrue(kept.lines(290...292).allSatisfy { isColoured($0) })
        XCTAssertEqual(recorder.parses.count, 1, "the tree colours them now")
    }
}
