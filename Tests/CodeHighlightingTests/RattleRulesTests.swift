//
//  RattleRulesTests.swift
//  CodeHighlightingTests
//
//  Rattle as its compiler reads it: contracts, ghost code, contextual words, and AnTT inside the braces.
//
//  Created by David Sherlock on 12/22/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import CodeLanguage
import XCTest

@testable import CodeHighlighting

@MainActor
final class RattleRulesTests: XCTestCase {
    func testAContractsTextIsAnTT() {
        for clause in [
            "requires", "ensures", "ensures hit", "requires*", "always io", "canceled", "panics_only_if", "total_if", "spec", "ghost n:",
            "for \"x86-64-v3\"",
        ] {
            let painted = PaintedKinds("fn f()\n    \(clause) { λ use(x) if ℕ x.now {a = b'z'} -- fn 1\n    }\n{ if use(1) {} }\n", .rattle)
            let word = String(clause.split(whereSeparator: { " *".contains($0) })[0])
            XCTAssertEqual(painted.kind(word), .keyword, clause)
            XCTAssertEqual(painted.kind("λ"), .keyword, clause)
            XCTAssertNil(painted.kind("if ℕ"), "`if` is a name in AnTT: \(clause)")
            XCTAssertEqual(painted.kind("ℕ"), .type, clause)
            XCTAssertEqual(painted.kind(".now", 1), .property, clause)
            XCTAssertEqual(painted.kind("-- fn"), .comment, clause)
            XCTAssertEqual(painted.kind("fn 1"), .comment, clause)
            XCTAssertEqual(painted.kind("if use"), .keyword, "the body is Rattle again: \(clause)")
        }
    }

    func testBothBracesOfAGhostMemberAndProve() {
        let painted = PaintedKinds(
            "trait T {\n    ghost top: { match → ℕ } = { λ while. 1 };\n}\nfn f() { prove! { loop < 2 }; loop {} }\n", .rattle)
        XCTAssertEqual(painted.kind("top"), .property)
        XCTAssertNil(painted.kind("match"))
        XCTAssertNil(painted.kind("while"))
        XCTAssertEqual(painted.kind("λ"), .keyword)
        XCTAssertNil(painted.kind("loop < 2"))
        XCTAssertEqual(painted.kind("loop {}"), .keyword)
    }

    func testAContractEndsAtItsOwnBrace() {
        let painted = PaintedKinds(
            "fn f()\n    ensures {\n        {x = {y = {z}}} \"}\" -- }\n        {- } -} loop\n    }\n{ loop {} }\n", .rattle)
        XCTAssertNil(painted.kind("loop\n"), "braces in a string or a comment close nothing")
        XCTAssertEqual(painted.kind("loop {}"), .keyword)
    }

    func testGhostCodeReadsAnTTsMarks() {
        let painted = PaintedKinds(
            """
            ghost {
                from std.List use map
                pattern abbrev one : 𝕀
                instance local : one
                x = let instance y = one in y
                instances all = local
                {- loop {- nests -} while -}
            }
            while x {}
            """, .rattle)
        for mark in ["from", "pattern", "instance local", "instance y", "instances"] { XCTAssertEqual(painted.kind(mark), .keyword, mark) }
        XCTAssertEqual(painted.kind("𝕀"), .type)
        XCTAssertEqual(painted.kind("loop"), .comment)
        XCTAssertEqual(painted.kind("while -}"), .comment)
        XCTAssertEqual(painted.kind("while x"), .keyword)
    }

    func testCommentsNestAndGenericNamesArePainted() {
        let painted = PaintedKinds("/* a /* b */ let */ fn same<T: Copy>(x: Shelf) {} // let\n", .rattle)
        XCTAssertEqual(painted.kind("let */"), .comment)
        XCTAssertEqual(painted.kind("// let", 3), .comment)
        XCTAssertEqual(painted.kind("same"), .function)
        XCTAssertEqual(painted.kind("Shelf"), .type)
    }

    func testAQuotedOrCommentedClauseOpensNothing() {
        let painted = PaintedKinds("let a = \"requires {\"; // ensures {\nlet c = '\"'; while x {}\n", .rattle)
        XCTAssertEqual(painted.kind("let c"), .keyword)
        XCTAssertEqual(painted.kind("while"), .keyword)
    }

    func testContextualWordsAreNamesElsewhere() {
        let names = PaintedKinds("let (spec, always, level, logic, pin, asm, safe, finally) = x;\n", .rattle)
        for word in ["spec", "always", "level", "logic", "pin", "asm", "safe", "finally"] { XCTAssertNil(names.kind(word), word) }
        let words = PaintedKinds(
            "safe fn a() {}\nasm fn b<level l>(s: &pin mut S) logic l {}\ndo { c() } finally { d() }\n", .rattle)
        for word in ["safe", "asm", "level", "pin", "logic", "do", "finally"] { XCTAssertEqual(words.kind(word), .keyword, word) }
    }

    func testRustsLiterals() {
        let text = "let t = (r#\"a \"b\" c\"#, b\"x\", '\\'', b'a', '\\u{1F600}', 0xFF_u8, 1_000usize, 2.5e-3f64, true); let r: &'a str;\n"
        let painted = PaintedKinds(text, .rattle)
        for literal in ["r#\"a \"b\" c\"#", "b\"x\"", "'\\''", "b'a'", "'\\u{1F600}'"] {
            XCTAssertEqual(Set(painted.kinds(along: literal)), [.string], literal)
        }
        for literal in ["0xFF_u8", "1_000usize", "2.5e-3f64", "true"] {
            XCTAssertEqual(Set(painted.kinds(along: literal)), [.number], literal)
        }
        XCTAssertEqual(painted.kind("'a str"), .attribute)
        XCTAssertEqual(painted.kind("str;"), .type)
    }

    func testNamesAttributesAndMacros() {
        let painted = PaintedKinds(
            "#[cfg(any(a, b))]\nstruct point;\nconst MAX: T = run::<Vec<u8>>(1);\nmacro_rules! Weigh { () => { assert!(a != b) } }\n",
            .rattle)
        XCTAssertEqual(Set(painted.kinds(along: "#[cfg(any(a, b))]")), [.attribute])
        XCTAssertEqual(painted.kind("point"), .type)
        XCTAssertEqual(painted.kind("MAX"), .number, "a constant wears the constants' colour")
        XCTAssertEqual(painted.kind("run"), .function)
        XCTAssertEqual(painted.kind("macro_rules!"), .keyword)
        XCTAssertEqual(painted.kind("Weigh"), .function)
        XCTAssertEqual(painted.kind("assert!"), .function)
        XCTAssertNil(painted.kind("a != b"))
    }

    func testTheOutlineFindsEachBodyPastItsContract() throws {
        let text = """
            pub(crate) mod shelves;
            impl<T: Clone> Clone for Vec<T> {
                #[total]
                pub fn at(&self, index: usize) -> &T
                    requires { index < length self.now }
                    ensures first { a ≡ b }

                    ensures second {
                        c ≡ d
                    }
                {
                    let here = 1;
                }
                fn next(&self) {}
            }
            pub enum Status { Empty }
            unsafe trait Mark {}
            macro_rules! square { () => {} }
            """
        let symbols = RegexOutline.symbols(in: text, language: .rattle)
        XCTAssertEqual(symbols.map(\.name), ["shelves", "Clone for Vec<T>", "at", "next", "Status", "Mark", "square"])
        XCTAssertEqual(symbols.map(\.kind), [.module, .type, .function, .function, .enumeration, .type, .function])
        let at = try XCTUnwrap(symbols[2].scopeRange)
        let ns = text as NSString
        XCTAssertTrue(NSLocationInRange(ns.range(of: "let here").location, at), "the body, not the first clause's braces")
        XCTAssertFalse(NSLocationInRange(ns.range(of: "fn next").location, at))
        XCTAssertNil(symbols[0].scopeRange, "a module in another file has no body here")
    }
}
