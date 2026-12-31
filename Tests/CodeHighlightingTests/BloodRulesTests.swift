//
//  BloodRulesTests.swift
//  CodeHighlightingTests
//
//  Blood as its grammar reads it: words that are keywords only where their construct starts, strings with holes, and
//  the outline.
//
//  Created by David Sherlock on 12/31/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import CodeLanguage
import XCTest

@testable import CodeHighlighting

@MainActor
final class BloodRulesTests: XCTestCase {
    func testAWordIsAKeywordOnlyWhereItsConstructStarts() {
        for (code, word) in [
            ("scope { x }", "scope"), ("scope(max_concurrency = 4) { x }", "scope"), ("let w = race { a, b }", "race"),
            ("layer Memory: Store {", "layer"), ("type Percent = u64", "type"), ("test \"adds\" {", "test"),
            ("fn f() -> u64 fails { Bad } {", "fails"), ("fn f() -> u64 fails E {", "fails"), ("fn f() needs { Clock } {", "needs"),
            ("    requires n > 0", "requires"), ("assert x == 1", "assert"), ("defer close(f)", "defer"), ("let q = quote { x }", "quote"),
            ("with_timeout(t) { x }", "with_timeout"),
        ] {
            XCTAssertEqual(PaintedKinds(code, .blood).kind(word), .keyword, code)
        }
        for (code, word) in [
            ("let x = scope + 1", "scope"), ("match scope {", "scope"), ("if b == quote {", "quote"), ("let all: u64 = 1", "all"),
            ("f(race, 1)", "race"), ("let n = needs.len", "needs"), ("let d = default is .Some", "default"), ("a = test", "test"),
        ] {
            XCTAssertNil(PaintedKinds(code, .blood).kind(word), code)
        }
    }

    func testAMemberIsNeverAKeyword() {
        XCTAssertEqual(PaintedKinds("token.fn = 1", .blood).kind(".fn", 1), .property)
        XCTAssertEqual(PaintedKinds("r.with_timeout(t)", .blood).kind("with_timeout"), .function)
        XCTAssertEqual(PaintedKinds("Node { fails: [], x: 1 }", .blood).kind("fails"), .property)
        XCTAssertNil(PaintedKinds("fn f(r#type: u64) { r#type }", .blood).kind("r#type }"))
    }

    func testAHoleIsCodeInAPlainAndInABlockString() {
        for quote in ["\"", "\"\"\""] {
            let painted = PaintedKinds("let s = \(quote)one $name, two ${u.total()} three\(quote) + after", .blood)
            XCTAssertEqual(painted.kind("one"), .string, quote)
            XCTAssertEqual(painted.kind("$name"), .variable, quote)
            XCTAssertEqual(painted.kind(", two"), .string, quote)
            XCTAssertEqual(painted.kind("total"), .function, quote)
            XCTAssertEqual(painted.kind(" three", 1), .string, quote)
            XCTAssertNil(painted.kind("after"), quote)
        }
    }

    func testTheTextAfterAHoleEndsWithItsOwnString() {
        // A plain string's close, with more strings on the line; quoted words inside a block string.
        let plain = PaintedKinds("f(\"a ${x} b\", code, \"c\")", .blood)
        XCTAssertEqual(plain.kind(" b\"", 1), .string)
        XCTAssertNil(plain.kind("code"))
        let block = PaintedKinds("let t = \"\"\"\n  is ${x}, and \"quoted\" text\n  more\n  \"\"\"\nlet n = 1", .blood)
        for word in ["and", "quoted", "text", "more"] { XCTAssertEqual(block.kind(word), .string, word) }
        XCTAssertEqual(block.kind("let n"), .keyword)
    }

    func testALetterThatClosesAStringOpensNoOther() {
        // The `b"` and `r"` that end these strings are not the start of a `b"…"` or an `r"…"`.
        for letter in ["b", "c", "r"] {
            let painted = PaintedKinds("let s = \"a${x}\(letter)\"\nlet next = 1\nlet t = \"z\"", .blood)
            XCTAssertEqual(painted.kind("let next"), .keyword, letter)
        }
        XCTAssertEqual(PaintedKinds("let s = \"$name\"\nlet next = \"z\"", .blood).kind("let next"), .keyword)
    }

    func testABraceInAStringsTextDoesNotHideAHolesEnd() {
        let painted = PaintedKinds("ir.push(\"size ${a * 2u64}, done } end\")", .blood)
        XCTAssertEqual(painted.kind("done"), .string)
        XCTAssertEqual(painted.kind("end"), .string)
        XCTAssertEqual(painted.kind("2u64"), .number)
    }

    func testStringsWithoutHoles() {
        for code in ["r\"$x\"", "r#\"a \"$x\" b\"#", "b\"$x\"", "c\"$x\"", "test \"costs $x\" {", "\"$$x\""] {
            XCTAssertEqual(PaintedKinds(code, .blood).kind("$x"), .string, code)
        }
        XCTAssertEqual(PaintedKinds("db.all(sql\"select 1\")", .blood).kind("sql"), .function)
    }

    func testNames() {
        let painted = PaintedKinds(
            "pub fn Line.total(line: Line, by: u64) -> u64 { std.sys.Clock.now(); xs.sort { a, b => a.qty }; MAX_LINES + pair.0 }", .blood)
        XCTAssertEqual(painted.kind("Line.total"), .type)
        XCTAssertEqual(painted.kind("total"), .function)
        XCTAssertEqual(painted.kind("line:"), .variable)
        XCTAssertEqual(painted.kind("by:"), .variable)
        XCTAssertEqual(painted.kind("u64"), .type)
        XCTAssertNil(painted.kind(".sys", 1), "a namespace")
        XCTAssertEqual(painted.kind("Clock"), .type)
        XCTAssertEqual(painted.kind("now"), .function)
        XCTAssertEqual(painted.kind("sort"), .function, "a call whose only argument is a closure")
        XCTAssertEqual(painted.kind("a, b"), .variable)
        XCTAssertEqual(painted.kind("qty"), .property)
        XCTAssertEqual(painted.kind("MAX_LINES"), .number)
        XCTAssertNil(painted.kind(".0", 1), "a tuple's member is no number")
    }

    func testTheOutline() throws {
        let text = """
            namespace shop.cart
            pub type Port = u16
            type Small = Port where self < 10

            pub linear struct Handle<T: std.Eq> { id: u64 }
            enum State { Empty }
            pub trait Store {
                fn read(key: str) -> str
            }
            priv layer Store.Memory: Store needs { std.sys.Clock } {
                fn read(key: str) -> str { key }
            }
            impl Area for Line { fn area(s: Self) -> f64 { 1.0 } }
            pub fn Line.total(l: Line) -> u64
                requires l.qty > 0
            {
                l.qty
            }
            test "adds up" { assert true }
            """
        let symbols = RegexOutline.symbols(in: text, language: .blood)
        XCTAssertEqual(
            symbols.map(\.name),
            [
                "shop.cart", "Port", "Small", "Handle", "State", "Store", "read", "Store.Memory", "read", "Area for Line", "Line.total",
                "adds up",
            ])
        let ns = text as NSString
        XCTAssertNil(symbols[1].scopeRange, "`type Port = u16` has no body, and the next declaration's is not its own")
        XCTAssertNil(symbols[2].scopeRange)
        let layer = try XCTUnwrap(symbols[7].scopeRange)
        XCTAssertTrue(NSLocationInRange(ns.range(of: "{ key }").location, layer), "the body, not the braces of `needs`")
        let total = try XCTUnwrap(symbols[10].scopeRange)
        XCTAssertTrue(NSLocationInRange(ns.range(of: "l.qty\n").location, total))
    }

    /// Text left open, or repeated far past anything written by hand, is painted in one pass and not once per opening.
    func testUnclosedTextIsPaintedOnce() {
        for (name, text) in [
            ("raw strings", String(repeating: "r#\"", count: 20_000)), ("a dotted chain", String(repeating: "a.", count: 40_000)),
            ("holes", "let a = \"" + String(repeating: "${", count: 20_000)), ("parameters", String(repeating: "fn f(a: ", count: 10_000)),
        ] {
            let started = Date()
            _ = PaintedKinds(text, .blood)
            XCTAssertLessThan(Date().timeIntervalSince(started), 5, name)
        }
    }
}
