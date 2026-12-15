//
//  ModernTypeScriptGrammarTests.swift
//  CodeHighlightingTests
//
//  The vendored TypeScript and PHP grammars parse syntax their older versions read as errors.
//
//  Created by David Sherlock on 12/16/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import CodeLanguage
import XCTest

@testable import CodeHighlighting

/// Upstream tree-sitter-typescript (v0.23.2, also its main) puts an ERROR node on each of these; the local patch
/// (`Grammars/tree-sitter-typescript/sidewatch-typescript-types.patch`) fixes them. tree-sitter-php fixed its own in
/// v0.25.1 and v0.25.2. An error spoils the colours around it, and a file with one has no unused variables found.
final class ModernTypeScriptGrammarTests: XCTestCase {
    func testTypeScriptTypesParseWithoutErrors() {
        let sources = [
            "export type * from './a';",
            "export type * as N from './a';",
            "let a: import('x').T[];",
            "let a: import('x').T | null;",
            "let a: Array<import('x').T>;",
            "let a: import('x').T<string>;",
            "type A = import('x').T extends string ? 1 : 2;",
            "interface A<in T, out U, in out V, const W> {}",
        ]
        // What the patch must leave as it was.
        let before = [
            "let a: import('x').T;", "const a = import('x').then((m) => m.b < 3);", "type A<out> = out;", "let out = 1; out++;",
            "export * from './a';", "export type { A } from './a';", "export type A = string;",
        ]
        for language in [Language.typescript, .tsx] {
            for source in sources + before {
                XCTAssertEqual(TreeSitterHighlighter.parseErrorCount(in: source, language: language), 0, "\(language.rawValue): \(source)")
            }
        }
    }

    func testPHPParsesWithoutErrors() {
        for source in [
            "<?php class A { const string REQUIRE = 'a'; private const array DEFAULT = []; }",
            "<?php $a = (array) require 'a.php';",
            "<?php $a = clone($b, ['c' => 1]);",
        ] {
            XCTAssertEqual(TreeSitterHighlighter.parseErrorCount(in: source, language: .php), 0, source)
        }
    }
}
