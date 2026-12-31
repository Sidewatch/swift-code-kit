//
//  BloodRules.swift
//  CodeHighlighting
//
//  The regex rule table for Blood.
//
//  Created by David Sherlock on 12/31/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

/// Blood (blood-lang.org), from its official grammar's word lists and its language reference. Most of its keywords
/// are words only where their construct starts (`scope {`, `test "…"`, `type Name`), so each is a keyword only
/// there and a variable called `all` or a field called `type` stays a name. A `${…}` or `$name` hole in a string,
/// plain or `"""`, is code; `r"…"`, `b"…"` and `c"…"` have none.
/// Later rules repaint earlier ones, so names come before the keywords; strings and comments paint last.
extension RuleTables {
    static let blood: [(String, TokenKind)] =
        [
            ("(?<![\\s\\S])#![^\\n]*", .comment), (bloodRaw, .string), (bloodBytes, .string), (bloodCharacter, .string),
            (bloodTestName, .string),
        ]
        // One tail rule finds the tails of both forms: a tail's search is a pass over the text.
        + interpolatedStringPieces(
            [
                InterpolatedStringForm(
                    open: "\"\"\"\(bloodNotAfterName)", close: "\"\"\"", literal: "\(bloodText)|\"(?!\"\")", hole: bloodHole,
                    holeOpen: bloodHoleOpen, afterHole: bloodInBlock, multiline: true),
                InterpolatedStringForm(
                    open: "\"(?!\"\")\(bloodNotAfterName)", close: "\"", literal: bloodText, hole: bloodHole, holeOpen: bloodHoleOpen,
                    multiline: true),
            ], holeClose: "\\}", afterHole: bloodAfterHole, skip: bloodSkip)
        + [
            // After a dot any word is a member, unless the dots lead to a type (`std.sys.Clock`): those are namespaces.
            ("\(bloodDot)[a-z_]\\w*+(?!(?:\\.[a-z_]\\w*+){0,8}+\\.[A-Z])", .property),
            ("\\br#[A-Za-z_]\\w*", .identifier),
            // A field, a label or an initialiser.
            ("\(bloodName)(?=[ \\t]*:)", .property),
            // `f(x)`, `f<T>(x)`, and a call whose only argument is a closure: `xs.filter { x => x.ok }`.
            ("\(bloodName)(?=[ \\t]*\\(|\(bloodTypeArguments)\\(|[ \\t]*\(bloodClosureOpen))", .function),
            (bloodParameters + "\(bloodName)(?=[ \\t]*(?:[,:|]|=>))", .variable),
            ("\\b(?:let(?:[ \\t]+mut)?|for)[ \\t]+\(bloodName)", .identifier),
            (
                "\\b(?:[A-Z]\\w*|(?:simd|buf)(?=<)|(?<!\\.)"
                    + prefixTree(["bool", "str", "u8", "u16", "u32", "u64", "i8", "i16", "i32", "i64", "f16", "f32", "f64"]) + "\\b)",
                .type
            ),
            declaration(after: ["namespace"], name: "[A-Za-z_][\\w.]*"),
            declaration(after: ["const"], name: bloodName, .number),
            // Numbers and constants. A constant has two letters or a `_`: `F32` and `V4` are variants.
            (
                "\\b(?:true|false|[A-Z]\\d*[A-Z_][A-Z\\d_]*|(?:0[xX][\\da-fA-F_]+|0[oO][0-7_]+|0[bB][01_]+|\\d[\\d_]*(?:\\.\\d[\\d_]*)?(?:[eE][+-]?\\d[\\d_]*)?)(?:[iu](?:8|16|32|64)|f(?:32|64))?)\\b",
                .number
            ),
            // A tuple's member, `pair.0`.
            ("\\.(?=\\d)(?<=[)\\]]\\.|\\b[A-Za-z_]\\w{0,30}\\.)\\d+\\b", .identifier),
            bloodKeywords,
            ("\\bself\\b", .variable),
            ("@#[\\da-fA-F]+|@[A-Za-z_]\\w*(?:\\.[A-Za-z_]\\w*)*", .attribute),
            // A name put into a string or into a `quote`'s code: `$target`.
            ("\\$[A-Za-z_]\\w*", .variable),
            // A string's tag: `sql"select …"`.
            ("\\b(?![rbc]\")[a-z_]\\w*+(?=\")(?<!\\$\\w{1,40})", .function),
        ]

    // MARK: Names

    /// A name that starts lowercase, a raw one (`r#type`) included.
    private static let bloodName = "\\b(?:r#)?[a-z_]\\w*+"
    /// Just after a member's dot: not a range's (`0..n`).
    private static let bloodDot = "(?<=\\.)(?<!\\.\\.)"

    /// `<T>`, with tuples and two more levels in it.
    private static let bloodTypeArguments: String = {
        let plain = "[^<>()\\n]|\\([^()\\n]*+\\)"
        return "<(?:\(plain)|<(?:\(plain)|<[^<>\\n]*+>)*+>)*+>"
    }()

    // MARK: Keywords

    /// Every keyword as one rule, so one pass over the text: the words that are keywords anywhere but after a dot
    /// (`token.fn`), then those that are keywords only where their construct starts.
    private static let bloodKeywords: (String, TokenKind) = {
        let anywhere: Set<String> = [
            "break", "catch", "const", "continue", "else", "enum", "fn", "for", "if", "impl", "in", "is", "let", "loop", "match",
            "move", "mut", "priv", "pub", "return", "struct", "where", "while",
        ]
        let before: [(words: Set<String>, next: String)] = [
            (
                ["as", "bundle", "default", "dyn", "extern", "layer", "linear", "namespace", "service", "shareable", "trait", "type"],
                "[ \\t]+(?!is\\b)[A-Za-z_]"
            ),
            (["needs", "fails"], "[ \\t]*\\{|[ \\t]+[A-Z]"),
            (["requires", "ensures"], "[ \\t]+[^ \\t=:)\\]},]|[ \\t]*$"),
            (["test", "prop"], "[ \\t]+\""),
            (["view"], "[ \\t]+[A-Za-z_\\[(|$]"),
            (["from"], "[ \\t]+[a-z_{]"),
            (["assert", "defer", "errdefer", "fail", "try"], "[ \\t]*[!({\\[\"']|[ \\t]+[\\w.$~-]"),
            (["all", "fork", "provide", "quote", "race", "race_ok", "scope"], "[ \\t]*\\{"),
            (["scope"], "[ \\t]*\\([ \\t]*max_concurrency\\b"),
            (["with_timeout"], "[ \\t]*\\("),
        ]
        let branches = [prefixTree(anywhere) + "\\b"] + before.map { prefixTree($0.words) + "\\b(?=\($0.next))" }
        // `match scope {` and `a == quote {` read a variable.
        let variable = "(?<!(?:\\b(?:if|in|match|while)|[=!<>]=)[ \\t](?:all|fork|provide|quote|race|race_ok|scope))"
        return ("(?<!\\.)\\b(?:\(branches.joined(separator: "|")))\(variable)", .keyword)
    }()

    // MARK: Strings

    /// `r"…"`, `r#"…"#`: no escapes and no holes, across lines. Never just after a hole, where the letter is the
    /// string's last (`"${n}r"`). One left open runs to the end of the text, so it is searched once.
    private static let bloodRaw = "(?<![\\w}$])r(?<hashes>#*)\"[^\"]*+(?:\"(?!\\k<hashes>)[^\"]*+)*+(?:\"\\k<hashes>)?"
    /// `b"…"` and `c"…"`: escapes and no holes.
    private static let bloodBytes = "(?<![\\w}$])[bc]\"(?:[^\"\\\\]|\\\\[\\s\\S])*\""
    private static let bloodCharacter = "'(?:[^'\\\\\\n]|\\\\(?:u\\{[^}\\n]*\\}|x[\\da-fA-F]{2}|.))'"
    /// What a test is called: a `$` in it is only a dollar.
    private static let bloodTestName = "(?<=\\b(?:test|prop)[ \\t]{1,8})\"(?:[^\"\\\\\\n]|\\\\.)*\""
    /// One character of a string's text: `$$` is a dollar, and so is a `$` no hole follows.
    private static let bloodText = "[^\"\\\\$\\n]|\\\\[\\s\\S]|\\$\\$|\\$(?![{$A-Za-z_])"
    /// `$name`, or `${…}` with braces two deep and strings in it that may hold a hole of their own.
    private static let bloodHole: String = {
        let leaf = "\"(?:[^\"\\\\$\\n]|\\\\.|\\$(?!\\{)|\\$\\{[^{}\"\\n]*\\})*\""
        return "\\$[A-Za-z_]\\w*+|\\$\\{(?:[^{}\"\\n]|\(leaf)|\\{(?:[^{}\"\\n]|\(leaf))*\\})*\\}"
    }()
    private static let bloodHoleOpen = "\\$[{A-Za-z_]"
    /// A hole's `}`: one with no other `}` ahead that could be the hole's, or with its own `${` just behind; or the end of a `$name`, which a cheap look back for no
    /// `$` before the word rules out first.
    private static let bloodAfterHole =
        "(?:(?<=\\})(?:(?![^\"\\n{}]*\\})|(?<=\\$\\{[^{}\\n]{0,80}\\}))|\\b(?!\\w)(?<![^$\\w]\\w{1,31})(?<=\\$[A-Za-z_]\\w{0,40}))"
    /// Whether the text after a hole is a block string's: its line holds an even number of quotes up to its end or a
    /// `"""`, where a plain string's close is one more.
    private static let bloodInBlock =
        "(?!\"\\})(?=(?:[^\"\\\\\\n]|\\\\.|\"(?!\"\")(?:[^\"\\\\\\n]|\\\\.)*+\")*+(?:\"\"\"|$))"
    /// A quote just after a `$name` closes its string and never opens one.
    private static let bloodNotAfterName = "(?<!\\$[A-Za-z_]\\w{0,40}\"{1,3})"
    private static let bloodSkip = ["//[^\\n]*", bloodRaw, bloodBytes, bloodCharacter]

    // MARK: Parameters

    /// What a closure starts with, before its `=>`: `{ x =>`, `{ mut a, b: T =>`, `{ (a: T) -> R =>`, `{ =>`.
    private static let bloodClosureOpen =
        "\\{[ \\t]*(?:(?:(?:mut|move)[ \\t]+)?[a-z_]\\w*(?:[ \\t]*:[^{}=,\\n]*)?(?:[ \\t]*,[ \\t]*|(?=[ \\t]*=>)))*(?:\\([^()\\n]*\\)[ \\t]*->[^{}=\\n]*)?[ \\t]*=>"
    /// Where a name is a parameter's: the round brackets of a function, a layer, a property test or a `loop` with state;
    /// a closure up to its arrow; a short closure's bars (`|x| x.ok`).
    private static let bloodParameters = RuleScope.marker(
        steppingOver: ["//[^\\n]*"],
        regions: "(?:\\b(?:fn|layer)[ \\t]+[\\w.#]+(?:<[^()\\n]*>)?|\\bprop[ \\t]+\"[^\"\\n]*\"[ \\t]*|\\bloop[ \\t]*)"
            + "\\([^()]*+(?:\\([^()]*+\\)[^()]*+)*+\\)|"
            + bloodClosureOpen + "|[(,=][ \\t]?\\|[^|(){}\\n]*\\|", within: 4000)
}
