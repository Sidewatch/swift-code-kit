//
//  GitignoreRulesTests.swift
//  CodeHighlightingTests
//
//  Tests for the ignore-file rule table, by git's pattern rules: comments only at a line's first glyph, `!`, the
//  anchoring and folder-only slashes, wildcards and escapes, each read back through a marker palette.
//
//  Created by David Sherlock on 12/2/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import XCTest
import AppKit
@testable import CodeHighlighting
import CodeLanguage

/// Tests for the ignore-file rule table, by git's pattern rules (`man gitignore`, PATTERN FORMAT).
@MainActor
final class GitignoreRulesTests: XCTestCase {

    /// One unique colour per token kind so a painted run reverse-maps to its kind; plain text maps to nil.
    private struct Markers: TokenColorProviding {
        static let kinds: [TokenKind] = [.comment, .string, .keyword, .type, .number, .function, .attribute, .variable, .property]
        func color(for kind: TokenKind) -> NSColor {
            if kind == .identifier { return foreground }
            return NSColor(deviceRed: CGFloat((Self.kinds.firstIndex(of: kind) ?? -1) + 1) / 100, green: 0, blue: 0, alpha: 1)
        }
        var foreground: NSColor { NSColor(deviceRed: 0, green: 0, blue: 0, alpha: 1) }
        static func kind(of color: NSColor) -> TokenKind? {
            guard let c = color.usingColorSpace(.deviceRGB) else { return nil }
            let i = Int(round(c.redComponent * 100)) - 1
            return kinds.indices.contains(i) ? kinds[i] : nil
        }
    }

    private let document = """
        # What Plugin Check skips
        /vendor/
        build/
        tests
        !build/keep.txt
        !/root-only
        docs/**/draft-?.md
        report-[0-9].csv
        data-[[:digit:]].bin
        \\#literal-hash
        \\!literal-bang
        foo#bar
         # indented
        a\\*b
        """

    /// The kind painted on the `offset`th UTF-16 unit of the line holding `line`, nil for plain text.
    private func kind(_ line: String, at offset: Int) -> TokenKind? {
        let storage = NSTextStorage(string: document)
        SyntaxHighlighter(language: .gitignore, colors: Markers()).highlight(storage, in: NSRange(location: 0, length: storage.length))
        let ns = storage.string as NSString
        let r = ns.range(of: line)
        XCTAssertNotEqual(r.location, NSNotFound, line)
        guard r.location != NSNotFound,
            let color = storage.attribute(.foregroundColor, at: r.location + offset, effectiveRange: nil) as? NSColor
        else { return nil }
        return Markers.kind(of: color)
    }

    func testIgnoreFilesInGitsSyntaxAreGitignore() {
        for name in [".gitignore", ".distignore", ".dockerignore", ".stylelintignore", ".vscodeignore", ".helmignore"] {
            XCTAssertEqual(Language.detect(filename: name), .gitignore, name)
        }
    }

    func testACommentIsALineWhoseFirstGlyphIsAHash() {
        XCTAssertEqual(kind("# What Plugin", at: 0), .comment)
        XCTAssertEqual(kind("# What Plugin", at: 10), .comment)
        XCTAssertNil(kind("foo#bar", at: 3), "a # inside a pattern is part of it")
        XCTAssertNil(kind(" # indented", at: 1), "git trims nothing before the #: this is a pattern")
        XCTAssertEqual(kind("\\#literal-hash", at: 0), .string, "an escaped # is a literal")
        XCTAssertNil(kind("\\#literal-hash", at: 3))
    }

    func testTheSlashesThatChangeWhatAPatternMatches() {
        XCTAssertEqual(kind("/vendor/", at: 0), .keyword, "a leading slash anchors the pattern to this folder")
        XCTAssertNil(kind("/vendor/", at: 1))
        XCTAssertEqual(kind("/vendor/", at: 7), .keyword, "a trailing slash matches folders only")
        XCTAssertEqual(kind("build/\n", at: 5), .keyword)
        XCTAssertNil(kind("build/keep", at: 5), "a slash in the middle of a path is a separator")
        XCTAssertNil(kind("tests", at: 0))
    }

    func testNegation() {
        XCTAssertEqual(kind("!build/keep.txt", at: 0), .keyword)
        XCTAssertEqual(kind("!/root-only", at: 1), .keyword, "a negated pattern can be anchored too")
        XCTAssertEqual(kind("\\!literal-bang", at: 0), .string, "an escaped ! is a literal")
    }

    func testWildcards() {
        let line = "docs/**/draft-?.md"
        XCTAssertEqual(kind(line, at: 5), .type)
        XCTAssertEqual(kind(line, at: 6), .type)
        XCTAssertEqual(kind(line, at: 14), .type)
        XCTAssertEqual(kind("report-[0-9].csv", at: 7), .type)
        XCTAssertEqual(kind("data-[[:digit:]].bin", at: 15), .type, "a POSIX class inside a range closes with the range")
        XCTAssertNil(kind("data-[[:digit:]].bin", at: 16))
        XCTAssertEqual(kind("a\\*b", at: 1), .string, "an escaped star is a literal, not a wildcard")
        XCTAssertEqual(kind("a\\*b", at: 2), .string)
    }
}
