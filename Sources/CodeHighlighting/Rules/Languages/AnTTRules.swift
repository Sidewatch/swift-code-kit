//
//  AnTTRules.swift
//  CodeHighlighting
//
//  The regex rule table for AnTT, and the part of it Rattle's contracts use.
//
//  Created by David Sherlock on 12/22/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

/// AnTT, the proof assistant in Anthropic's Rattle repository, from its word list (`antt/tools/words/words.json`)
/// and surface syntax: a name is any run of characters but spaces and `" ( ) , . ; @ { } « » ⦃ ⦄`, so `a--b`,
/// `λx` and `n+n` are names and a word counts only where it stands whole. `--` comments and nesting `{- -}` ones
/// (the language table adds both); `"…"` strings; bytes `b'a'` and numerals as numbers; the reserved words, with
/// `pattern`, `instance`, `instances` and `from` only where they mark a declaration or an import; the name a
/// signature declares as a function; a name that opens with a capital or ℕ ℤ ℚ ℝ, and the sorts 𝕀 and 𝔽, as
/// types; a lower-case projection (`x.now`) as a property. `«in»` is a name, not a word.
extension RuleTables {
    /// A character of a name.
    private static let anttName = "[^\\s\"(),.;@{}«»⦃⦄]"
    /// Where a whole word starts and ends; the character class's own first character is looked at before it.
    private static let anttStart = "(?<![^\\s\"(),;@{}»⦃⦄])"
    private static let anttEnd = "(?!\(anttName)|[«»]|\\.[^\\s\"(),.;@{}»⦃⦄])"

    static let antt: [(String, TokenKind)] =
        [
            doubleQuotedOneLine,
            // The names a signature declares: `f {ℓ} : T`, `true false : Bool`; never a line of a term (`→ B`).
            (
                "^[ \\t]*(?!let[ \\t])(?:(?![=→×↦|:]\\s)\(anttName)+[ \\t]+)*(?![=→×↦|:]\\s)\(anttName)+(?=[ \\t]*(?:\\{[^{}\\n]*\\}[ \\t]*)?(?<=[\\s}]):(?:\\s|$))",
                .function
            ),
            // The name a line declares, after its marks; `record origin { … }` in a term updates a value.
            ("^[ \\t]*(?:(?:pub|axiom|unfoldable|abbrev)[ \\t]+)*(?:data|record|module|mod)[ \\t]+(?!_\\s)\(anttName)+", .type),
            ("^[ \\t]*(?:pub[ \\t]+)?ruleset[ \\t]+\(anttName)+", .function),
        ] + anttTerm

    /// What a term is made of, the part a Rattle contract holds.
    static let anttTerm: [(String, TokenKind)] = [
        ("[A-Zℕℤℚℝ](?<![^\\s\"(),.;@{}»⦃⦄][A-Zℕℤℚℝ])\(anttName)*", .type),
        ("(?=[𝕀𝔽])\(anttStart)(?:𝕀|𝔽)\(anttEnd)", .type),
        ("\\.(?<=[^\\s(,;{]\\.)(?![A-Zℕℤℚℝ])\(anttName)+", .property),
        (
            "(?=[a-zTλ])\(anttStart)(?:abbrev|as|axiom|coe|com|data|deriving|do|elim|fcoe|hcom|in|infix[lr]?|let|mod|module"
                + "|mutual|open|package|pub|record|ruleset|tcoe|Type|unfold|unfoldable|unfolding|use|where|λ)(?:\(anttEnd)|(?<=\\bpackage)(?=\\.))",
            .keyword
        ),
        // The marks that are names anywhere else.
        ("(?=p)\(anttStart)pattern(?=[ \\t]+(?:unfoldable[ \\t]+)?abbrev[ \\t])", .keyword),
        ("^[ \\t]*instance(?=[ \\t]+[^\\s:=])", .keyword),
        ("(?=i)(?<=\\blet )instance(?=[ \\t]+[^\\s:=])", .keyword),
        ("^[ \\t]*(?:pub[ \\t]+)?instances(?=[ \\t]+\(anttName)+[ \\t]+=)", .keyword),
        // Looks only so far for its `use`: to the line's end, a long line of `from`s would take minutes.
        ("(?:^|(?<=\\{)|(?<=\\bpub ))[ \\t]*from(?=[ \\t][^\\n\"]{0,300}?(?:\\suse\\b|$))", .keyword),
        (
            "(?=\\d)\(anttStart)(?:0x[\\da-fA-F]+(?:_[\\da-fA-F]+)*|0o[0-7]+(?:_[0-7]+)*|0b[01]+(?:_[01]+)*|\\d+(?:_\\d+)*)\(anttEnd)",
            .number
        ),
        ("(?=b')\(anttStart)b'(?:\\\\x[\\da-fA-F]{2}|\\\\[\\\\\"'nrt0]|[ -&(-\\[\\]-~])'\(anttEnd)", .number),
    ]

    /// `"…"` with backslash escapes, ending at its line's end when nothing closes it.
    static let doubleQuotedOneLine: (String, TokenKind) = ("\"(?:[^\"\\\\\\n]|\\\\.)*\"", .string)
}
