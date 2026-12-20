//
//  HighlightedHTMLTests.swift
//  CodeHighlightingTests
//
//  The HTML entry falls through the editor's tiers: a language with no grammar is still coloured.
//
//  Created by David Sherlock on 9/24/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import AppKit
import XCTest
import CodeLanguage
@testable import CodeHighlighting

/// Every token kind blue, plain text black.
private struct EveryKindColoured: TokenColorProviding {
    func color(for kind: TokenKind) -> NSColor { .blue }
    var foreground: NSColor { .black }
}

@MainActor
final class HighlightedHTMLTests: XCTestCase {
    /// SCSS has no vendored grammar (the CSS grammar cannot parse `$vars`, `@mixin`, `%placeholders`
    /// or `//` comments); the editor paints it through the regex tables, and so must the HTML.
    func testALanguageWithoutAGrammarIsColouredThroughTheRegexTier() {
        let scss = "// Design tokens\n$primary: #336699;\n@mixin flex($dir: row) { display: flex; }\n"
        XCTAssertNil(TreeSitterHighlighter.highlightedHTML(scss, language: .scss), "the tree-sitter-only entry has nothing for SCSS")
        XCTAssertEqual(HighlightedHTML.tier(for: .scss), .regex)
        let html = HighlightedHTML.render(scss, language: .scss)
        XCTAssertTrue(html.contains("<span style=\"color:"), html)
        XCTAssertTrue(html.contains("Design tokens"), "the text survives")
        XCTAssertTrue(html.contains("$primary"), html)
        // Distinct roles wear distinct colours: a comment and a keyword-ish at-rule are not one run.
        let colours = Set(html.components(separatedBy: "color:").dropFirst().compactMap { $0.split(separator: "\"").first })
        XCTAssertGreaterThanOrEqual(colours.count, 2, "\(colours)")
    }

    func testTheTierOrderIsTheEditorsAndTheOutputIsEscaped() {
        XCTAssertEqual(HighlightedHTML.tier(for: .vue), .embeddedMarkup)
        XCTAssertEqual(HighlightedHTML.tier(for: .plainText), .regex)
        if TreeSitterHighlighter.supports(.swift) { XCTAssertEqual(HighlightedHTML.tier(for: .swift), .treeSitter) }
        let plain = HighlightedHTML.render("if a < b && c > \"d\" { }", language: .plainText)
        XCTAssertEqual(plain, "if a &lt; b &amp;&amp; c &gt; &quot;d&quot; { }", "plain text: escaped, no spans")
        let vue = HighlightedHTML.render("<template>\n  <div class=\"x\">hi</div>\n</template>\n", language: .vue)
        XCTAssertTrue(vue.contains("&lt;template"), vue)
        XCTAssertFalse(vue.contains("<template>"), "never raw markup")
    }

    /// A README shows PHP without `<?php`, and tree-sitter-php reads that as text: every fence was plain.
    func testAPHPSnippetWithoutItsTagIsColouredAndTheTagIsNotAdded() throws {
        try XCTSkipUnless(TreeSitterHighlighter(language: .php) != nil, "the grammar's queries are not here")
        let code = "function b( $x ) {\n    return 'hi';\n}\n"
        XCTAssertFalse(HighlightedHTML.render(code, language: .php).contains("<span"), "a whole file with no tag is text")
        let html = HighlightedHTML.renderSnippet(code, language: .php)
        let tagged = HighlightedHTML.render("<?php " + code, language: .php)
        XCTAssertTrue(tagged.hasSuffix(html), "coloured as it is in a file:\n\(html)\n\(tagged)")
        XCTAssertTrue(html.contains("<span style=\"color:"), html)
        XCTAssertFalse(html.contains("php"), "the tag it was read with is not shown: \(html)")
    }

    func testASnippetThatOpensItsOwnPHPIsLeftAsItIs() {
        for code in ["<?php echo 1;", "<ul>\n<?= $x ?>\n</ul>", "<p><? echo 1; ?></p>", "<b>\n<?PHP\necho 1; ?>"] {
            XCTAssertTrue(HighlightedHTML.opensPHP(code), code)
            XCTAssertEqual(
                HighlightedHTML.renderSnippet(code, language: .php), HighlightedHTML.render(code, language: .php), code)
        }
        XCTAssertFalse(HighlightedHTML.opensPHP("$xml = '<?xml version=\"1.0\"?>';"), "an XML declaration opens no PHP")
        XCTAssertEqual(
            HighlightedHTML.renderSnippet("a { color: red }", language: .css), HighlightedHTML.render("a { color: red }", language: .css))
    }

    /// A pasted terminal session: the commands are code, what they printed is not, and nothing is lost.
    func testOnlyTheCommandsOfASessionAreColoured() throws {
        try XCTSkipUnless(TreeSitterHighlighter(language: .bash) != nil && TreeSitterHighlighter(language: .python) != nil)
        let saved = HighlightTheme.colors
        HighlightTheme.colors = EveryKindColoured()
        defer { HighlightTheme.colors = saved }
        let code = "$ echo \"hi\" \\\n  \"there\"\nit's \"done\" <ok>\n(venv) me@mac:~ $ echo \"bye\""
        let lines = try XCTUnwrap(HighlightedHTML.renderFence(code, tag: "console")).components(separatedBy: "\n")
        func bash(_ piece: String) -> String { HighlightedHTML.renderSnippet(piece, language: .bash) }
        XCTAssertEqual(lines.prefix(2).joined(separator: "\n"), "$ " + bash("echo \"hi\" \\\n  \"there\""), "carried on by the backslash")
        XCTAssertEqual(lines.dropFirst(2).first, TreeSitterHighlighter.escapeHTML("it's \"done\" <ok>"), "what it printed stays plain")
        XCTAssertEqual(lines.last, "(venv) me@mac:~ $ " + bash("echo \"bye\""))
        let python = try XCTUnwrap(HighlightedHTML.renderFence(">>> x = \"a\"\nx = \"a\"", tag: "pycon")).components(separatedBy: "\n")
        XCTAssertTrue(python[0].contains("<span"), python[0])
        XCTAssertFalse(python[1].contains("<span"), python[1])
    }

    /// With no prompt in it, a `console` fence is commands throughout; a tag naming nothing is nil.
    func testAFenceWithoutAPromptIsCodeThroughout() {
        XCTAssertEqual(
            HighlightedHTML.renderFence("echo \"hi\"", tag: "console"), HighlightedHTML.renderSnippet("echo \"hi\"", language: .bash))
        XCTAssertNil(HighlightedHTML.renderFence("echo", tag: "text"))
    }
}
