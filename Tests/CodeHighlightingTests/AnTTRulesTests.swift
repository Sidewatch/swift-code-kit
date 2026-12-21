//
//  AnTTRulesTests.swift
//  CodeHighlightingTests
//
//  AnTT's words, names, literals and comments, by the samples of its own word list, and its outline.
//
//  Created by David Sherlock on 12/22/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import CodeLanguage
import XCTest

@testable import CodeHighlighting

@MainActor
final class AnTTRulesTests: XCTestCase {
    /// From `antt/tools/words/words.json` in anthropics/rattle: a text, and its keywords, numerals, strings and
    /// comments in order. (Its signs and holes have no colour of their own here.)
    private static let samples: [(text: String, tokens: [(TokenKind, String)])] = [
        ("x=--y a--b →--c [--d :--e", []),
        ("«in» -- c", [(.comment, "-- c")]),
        ("(-- c", [(.comment, "-- c")]),
        ("f x -- \"c\" in 0", [(.comment, "-- \"c\" in 0")]),
        ("\"-- in 0 \\\" λ\" 1", [(.string, "\"-- in 0 \\\" λ\""), (.number, "1")]),
        ("b'\"' b'(' b' '", [(.number, "b'\"'"), (.number, "b'('"), (.number, "b' '")]),
        ("b'ab' b'a'c xb'a' p.b'a' b'λ' b''", []),
        (
            "0 31 1_000 0x1f 0o37 0b1_1111 0≤n 3kg p.0 (p).1 1.x x_1 -1",
            [(.number, "0"), (.number, "31"), (.number, "1_000"), (.number, "0x1f"), (.number, "0o37"), (.number, "0b1_1111")]
        ),
        ("in in' M.in in.M (x).in «in» ◌«in»◌ let_ λx λ x. Type", [(.keyword, "in"), (.keyword, "λ"), (.keyword, "Type")]),
        ("package.lib.x «package».x lib.package", [(.keyword, "package")]),
        ("the rw simp Path V syntax ← ⊔", []),
        ("pattern abbrev f : T", [(.keyword, "pattern"), (.keyword, "abbrev")]),
        ("«pattern» abbrev pattern : pattern", [(.keyword, "abbrev")]),
        ("instance f : T", [(.keyword, "instance")]),
        ("instance pub f {ℓ} : T", [(.keyword, "instance"), (.keyword, "pub")]),
        ("instance : instance", []),
        (
            "f = let instance x = y in let instance = y in instance",
            [(.keyword, "let"), (.keyword, "instance"), (.keyword, "in"), (.keyword, "let"), (.keyword, "in")]
        ),
        ("pub from M {x = from} use from, a", [(.keyword, "pub"), (.keyword, "from"), (.keyword, "use")]),
    ]

    func testTheWordListsOwnSamples() {
        for sample in Self.samples {
            let painted = PaintedKinds(sample.text, .antt)
            var runs: [(kind: TokenKind, text: String)] = []
            var last: TokenKind?
            for (unit, kind) in zip(Array(sample.text.utf16), painted.kinds(along: sample.text)) {
                let counted = kind.flatMap { [.keyword, .number, .string, .comment].contains($0) ? $0 : nil }
                if let counted {
                    let piece = String(decoding: [unit], as: UTF16.self)
                    if last == counted { runs[runs.count - 1].text += piece } else { runs.append((counted, piece)) }
                }
                last = counted
            }
            XCTAssertEqual(runs.map { "\($0.kind) \($0.text)" }, sample.tokens.map { "\($0.0) \($0.1)" }, sample.text)
        }
    }

    func testBlockCommentsNest() {
        let painted = PaintedKinds("{- a {- b -} c -} zero\n", .antt)
        XCTAssertEqual(painted.kind("c -}"), .comment)
        XCTAssertNil(painted.kind("zero"))
    }

    func testDeclaredNamesAndTypes() {
        let painted = PaintedKinds(
            "data color : Type 0 where\n  red green : color\npub f' {ℓ} : 𝕀 → ℕ\nx = record origin { a = s.fst }\nlet go : T\n", .antt)
        XCTAssertEqual(painted.kind("color"), .type)
        XCTAssertEqual(painted.kind("red"), .function)
        XCTAssertEqual(painted.kind("green"), .function, "one signature may declare several names")
        XCTAssertEqual(painted.kind("f'"), .function)
        XCTAssertEqual(painted.kind("𝕀"), .type)
        XCTAssertEqual(painted.kind("ℕ"), .type)
        XCTAssertNil(painted.kind("origin"), "a record updated, not declared")
        XCTAssertEqual(painted.kind(".fst", 1), .property)
        XCTAssertNil(painted.kind("go"), "a let binds, it does not declare")
    }

    func testRulesetsAndInstances() {
        let painted = PaintedKinds("pub ruleset arithmetic (a)\ninstances local = a, b\ninstances = 1\n", .antt)
        XCTAssertEqual(painted.kind("arithmetic"), .function)
        XCTAssertEqual(painted.kind("instances local"), .keyword)
        XCTAssertNil(painted.kind("instances = 1"), "a name being defined")
    }

    func testALongLineOfImportsPaintsAtOnce() {
        let start = Date()
        let painted = PaintedKinds("pub from M use x\n" + String(repeating: "pub from ", count: 20_000), .antt)
        XCTAssertLessThan(Date().timeIntervalSince(start), 5, "it took minutes when each `from` read to the line's end")
        XCTAssertEqual(painted.kind("from M"), .keyword)
    }

    func testTheOutline() {
        let text = """
            mod Helpers
            pub record IsMeet {ℓ} (A : Type ℓ) : Type ℓ where
              pub idem : (a : A) → a
            ruleset arithmetic (a)
            mod _ {A : Type 0} where
              inner : A
            ◌+◌ : ℕ → ℕ
            const' {ℓ κ} : A
            const' a = a -- x : y
            """
        let symbols = RegexOutline.symbols(in: text, language: .antt)
        XCTAssertEqual(symbols.map(\.name), ["Helpers", "IsMeet", "idem", "arithmetic", "inner", "◌+◌", "const'"])
        XCTAssertEqual(symbols.map(\.kind), [.module, .type, .function, .function, .function, .function, .function])
    }
}
