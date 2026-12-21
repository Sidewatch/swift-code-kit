//
//  SOMLRulesTests.swift
//  CodeHighlightingTests
//
//  SOML as its draft specification v0.1 defines it: keys, strings, block strings, scalars and comments.
//
//  Created by David Sherlock on 12/22/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import CodeLanguage
import XCTest

@testable import CodeHighlighting

@MainActor
final class SOMLRulesTests: XCTestCase {
    func testAKeyIsWhateverItsColonFollowsDirectly() {
        for key in ["name", "x-forwarded-for", "404", "2024-01-01", "-30s", "true", "null"] {
            XCTAssertEqual(Set(PaintedKinds("\(key): 'x'\n", .soml).kinds(along: key)), [.property], key)
        }
        let inline = PaintedKinds("health: {path: '/x', every: 10s}\n", .soml)
        XCTAssertEqual(inline.kind("path"), .property)
        XCTAssertEqual(inline.kind("every"), .property, "after a comma")
    }

    func testAQuotedKeyIsOneNameWhateverItHolds() {
        for key in ["'the name'", "'#a'", "'a /* b'", "'a: b '", "\"\\u{61} 1\"", "\"say \\\"hi\\\"\""] {
            let painted = PaintedKinds("\(key): 1 # note\n", .soml)
            XCTAssertEqual(Set(painted.kinds(along: key)), [.property], key)
            XCTAssertEqual(painted.kind("1 #"), .number, key)
            XCTAssertEqual(painted.kind("# note"), .comment, key)
        }
    }

    func testAStringValueIsNeverAKeyOrAComment() {
        let painted = PaintedKinds("a: ':8080'\nb: 'port: 1 # x /* y'\nc: [ 'p', ':q' ]\nd: 'C:\\dir\\'\ne: \"a \\\" b\" # c\n", .soml)
        for value in ["':8080'", "'port: 1 # x /* y'", "'p'", "':q'", "'C:\\dir\\'", "\"a \\\" b\""] {
            XCTAssertEqual(Set(painted.kinds(along: value)), [.string], value)
        }
        XCTAssertNil(painted.kind(", ':q'"), "the comma between two strings")
        XCTAssertEqual(painted.kind("# c"), .comment)
    }

    func testABlockStringEndsAtALineOpeningWithTheSameRun() {
        let literal = "a:\n\t''''\n\t'''\n\tnote: 'x' # y\n\t'''\n\t'''''\n\t'''' # end\nb: 1\n"
        let painted = PaintedKinds(literal, .soml)
        XCTAssertEqual(painted.kind("note"), .string)
        XCTAssertEqual(painted.kind("# y"), .string)
        XCTAssertEqual(painted.kind("'''''"), .string, "a longer run is content")
        XCTAssertEqual(painted.kind("# end"), .comment)
        XCTAssertEqual(painted.kind("b: 1"), .property)
        let escaped = PaintedKinds("a:\n\t\"\"\"\n\t\\\"\"\" k: 1\n\t\"\"\"\nb: 2\n", .soml)
        XCTAssertEqual(escaped.kind("k: 1"), .string)
        XCTAssertEqual(escaped.kind("b: 2"), .property)
    }

    func testScalarsAreNumbersWholeAndMalformedOnesArePlain() {
        for value in [
            "0", "-17", "1_000_000", "0xFF8800", "0o644", "0b1010_1100", "0.75", "-0.5", "6.02e23", "1.5e-3", "1e5", "infinity",
            "-infinity", "2026-09-19", "2026-09-19T14:00:00Z", "2026-09-19T14:00:00.123456789-05:30", "30s", "1h30m", "-5m", "1.5s",
            "250ms", "1h2m3s4ms5us6ns", "true", "false", "null",
        ] {
            XCTAssertEqual(Set(PaintedKinds("a: \(value)/* c */\n", .soml).kinds(along: value)), [.number], value)
            XCTAssertEqual(Set(PaintedKinds("[1, \(value)]\n", .soml).kinds(along: value)), [.number], "in an array: \(value)")
        }
        for value in ["0xff", "0b2", "01", "1__0", "1e05", "no", "truex", "10.0.0.1", "1d"] {
            XCTAssertNil(PaintedKinds("a: \(value)\n", .soml).kind(value), value)
        }
    }

    func testOnlyALineFeedEndsAComment() {
        let painted = PaintedKinds("# one\u{2028}two\n/* a\nb: 1 */ c: 2\n", .soml)
        XCTAssertEqual(painted.kind("two"), .comment)
        XCTAssertEqual(painted.kind("b: 1"), .comment)
        XCTAssertEqual(painted.kind("c: 2"), .property)
    }
}
