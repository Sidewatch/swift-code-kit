//
//  HostileNestingTests.swift
//  CodeHighlightingTests
//
//  Files nested or left open far past anything written by hand: they must neither crash a grammar's
//  scanner nor hold a highlight pass for seconds.
//
//  Created by David Sherlock on 28/12/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import AppKit
import CodeLanguage
import SwiftTreeSitter
import XCTest

@testable import CodeHighlighting

@MainActor
final class HostileNestingTests: XCTestCase {

    private func tree(_ language: CodeLanguage.Language, _ text: String) throws -> MutableTree {
        let grammar = try XCTUnwrap(TreeSitterHighlighter.grammar(for: language), "\(language)")
        let parser = Parser()
        try parser.setLanguage(grammar.language)
        return try XCTUnwrap(parser.parse(text))
    }

    private func count(_ type: String, in node: Node?) -> Int {
        var found = 0
        node?.treeCursor.enumerateCurrentAndDescendents { if $0.nodeType == type { found += 1 } }
        return found
    }

    /// The Markdown scanner saves its open blocks into a 1,024-byte buffer, four bytes each after a five-byte head: 254
    /// of them. One more ran past the buffer and ended the process.
    func testMarkdownNestedPastTheScannersBufferParses() throws {
        for opener in [">", "> ", "- ", "* ", "+ ", "1. ", "1) "] {
            for depth in [253, 254, 255, 2_000] {
                let parsed = try tree(.markdown, "# Quotes\n\n" + String(repeating: opener, count: depth) + "deep\n\nafter\n")
                XCTAssertNotNil(parsed.rootNode, "\(depth) × \(opener)")
            }
        }
    }

    /// The other block openers at the limit: a fence, an indented block and HTML inside 254 quotes.
    func testMarkdownOpenersInsideFullNestingParse() throws {
        let quotes = String(repeating: ">", count: 254)
        for inner in [
            "```\ncode\n```", "~~~\ncode\n~~~", "     indented", "<div>\n</div>", "<!-- note -->", "<!DOCTYPE html>", "<?php ?>",
            "<script>",
        ] {
            XCTAssertNotNil(try tree(.markdown, quotes + " " + inner + "\n\nafter\n").rootNode, inner)
        }
    }

    /// Nesting a person could write is parsed as before: every quote is a block of its own up to the limit.
    func testMarkdownNestingUpToTheLimitIsKept() throws {
        for depth in [1, 12, 200, 254] {
            let parsed = try tree(.markdown, String(repeating: ">", count: depth) + " deep\n")
            XCTAssertEqual(count("block_quote", in: parsed.rootNode), depth)
        }
    }

    /// Text after a block nested too deep is still read: the heading is a heading.
    func testMarkdownAfterDeepNestingIsStillRead() throws {
        let parsed = try tree(.markdown, String(repeating: ">", count: 5_000) + " deep\n\n# After\n")
        XCTAssertEqual(count("atx_heading", in: parsed.rootNode), 1)
    }

    /// 100,000 opened brackets are one error node with no named child, which tree-sitter's query reads in the square of
    /// its length: 30 s on the main thread. Such a tree is left uncoloured.
    func testAFileOfUnclosedBracketsDoesNotHoldAPass() throws {
        for language in [CodeLanguage.Language.json, .javascript] {
            let text = String(repeating: "[", count: 100_000)
            let session = try XCTUnwrap(HighlightSession(language: language))
            let storage = NSTextStorage(string: text)
            let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
            session.highlight(in: storage, text: text, clip: NSRange(location: 0, length: storage.length))
            _ = session.symbols(text: text)
            let ms = Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start) / 1_000_000
            XCTAssertLessThan(ms, 1_500, "\(language)")
        }
    }

    /// Only a tree a query would run away on is left out: a broken file of a usual size, or a large one with names among
    /// its brackets, is coloured as before.
    func testOrdinaryBrokenFilesAreStillQueried() throws {
        XCTAssertFalse(try tree(.json, "{\"a\": [1, 2").isRunaway)
        XCTAssertFalse(try tree(.json, String(repeating: "[", count: 5_000)).isRunaway)
        XCTAssertFalse(try tree(.json, String(repeating: "[1, ", count: 30_000)).isRunaway)
        XCTAssertFalse(try tree(.json, "[" + String(repeating: "1, ", count: 60_000) + "1]").isRunaway)
        XCTAssertTrue(try tree(.json, String(repeating: "[", count: 100_000)).isRunaway)
        XCTAssertTrue(try tree(.json, String(repeating: "1, ", count: 2_000) + String(repeating: "[", count: 100_000)).isRunaway)
    }

    /// A broken JSON file still gets its colours.
    func testABrokenFileIsStillColoured() throws {
        let text = "{\"name\": \"value\", [[[["
        let session = try XCTUnwrap(HighlightSession(language: .json))
        let storage = NSTextStorage(string: text)
        XCTAssertTrue(session.highlight(in: storage, text: text, clip: NSRange(location: 0, length: storage.length)))
    }
}
