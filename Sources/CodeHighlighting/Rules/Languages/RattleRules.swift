//
//  RattleRules.swift
//  CodeHighlighting
//
//  The regex rule table for Rattle.
//
//  Created by David Sherlock on 12/22/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

/// Rattle (Anthropic's verified, Rust-like language), from its compiler's keyword table, clause parser and
/// reference: Rust's comments, strings, characters, lifetimes, numbers, attributes and macros; the compiler's
/// keywords, with `asm`, `safe`, `pin`, `finally`, `level`, `logic` and the clause words (`always`, `canceled`,
/// `panics_only_if`, `spec`, `total_if`) only where they are one; and the braces of a contract, a ghost form or
/// `prove!`, whose text is AnTT and is painted by AnTT's own rules.
extension RuleTables {
    static let rattle: [(String, TokenKind)] = {
        let string = "\\b[bc]?\"(?:[^\"\\\\]|\\\\[\\s\\S])*\"|\"(?:[^\"\\\\]|\\\\[\\s\\S])*\""
        let rawString = "\\b[bc]?r(?<hashes>#*)\"[\\s\\S]*?\"\\k<hashes>"
        let character =
            "\\bb?'(?:[^'\\\\\\n]|\\\\(?:u\\{[^}\\n]*\\}|x[\\da-fA-F]{2}|.))'|'(?:[^'\\\\\\n]|\\\\(?:u\\{[^}\\n]*\\}|x[\\da-fA-F]{2}|.))'"

        // A brace of AnTT to its match, four deep, with AnTT's own strings and comments stepped over.
        let piece = "[^{}\"-]++|\"(?:[^\"\\\\\\n]|\\\\.)*+\"|\\{-[\\s\\S]*?-\\}|--(?<![^\\s(){},;]--)[^\\n]*+|[\"-]"
        var braces = "\\{(?:\(piece))*+\\}"
        for _ in 0..<3 { braces = "\\{(?:\(piece)|\(braces))*+\\}" }

        let clause = "(?:requires|ensures|always|canceled|panics_only_if|spec|total_if)\\b\\*?(?:\\s+[A-Za-z_]\\w*)?"
        let ghost = "ghost(?:\\s+[A-Za-z_]\\w*\\s*[:=]?)?"
        let skip = ["//[^\\n]*", "/\\*[\\s\\S]*?\\*/", rawString, character, string]
        func scope(_ opening: String) -> String {
            RuleScope.marker(steppingOver: skip, regions: "\\b(?:\(opening))\\s*" + RuleScope.region(braces), within: 16_384)
        }
        // The second braces of `ghost value: { T } = { v }` need a scan of their own: a match marks one region.
        let contract =
            scope("\(clause)|\(ghost)|prove!|for\\s+\"[^\"\\n]*\"") + scope("ghost\\s+[A-Za-z_]\\w*\\s*:\\s*\(braces)\\s*=")

        let rust: [(String, TokenKind)] = [
            (rawString, .string),
            (string, .string),
            (character, .string),
            ("\\b[a-z_]\\w*(?=[ \\t]*(?:::[ \\t]*<[^<>()\\n]*(?:<[^<>()\\n]*>[^<>()\\n]*)*>[ \\t]*)?\\()", .function),
            ("\\b[A-Za-z_]\\w*!(?!=)", .function),
            declaration(after: ["fn"], .function),
            declaration(after: ["struct", "enum", "union", "trait", "type"]),
            ("\\bghost[ \\t]+[A-Za-z_]\\w*(?=[ \\t]*[:=])", .property),
            ("\\b[A-Z]\\w*", .type),
            ("\\b[A-Z][A-Z\\d_]+\\b", .number),
            wordTrie(
                [
                    "i8", "i16", "i32", "i64", "i128", "isize", "u8", "u16", "u32", "u64", "u128", "usize", "f32", "f64", "bool",
                    "char", "str",
                ], .type),
            (
                "\\b(?:0x[\\da-fA-F_]+|0o[0-7_]+|0b[01_]+|\\d[\\d_]*(?:\\.\\d[\\d_]*)?(?:[eE][+-]?[\\d_]+)?)(?:[iu](?:8|16|32|64|128|size)|f(?:32|64))?\\b",
                .number
            ),
            constants(["true", "false"]),
            wordTrie(
                [
                    "Self", "as", "async", "await", "break", "const", "continue", "crate", "do", "dyn", "else", "ensures", "enum",
                    "extern", "final", "fn", "for", "ghost", "if", "impl", "in", "let", "loop", "match", "mod", "move", "mut",
                    "pub", "ref", "requires", "return", "self", "static", "struct", "super", "trait", "type", "unsafe", "use",
                    "where", "while",
                ], .keyword),
            ("\\bmacro_rules![ \\t]*[A-Za-z_]\\w*", .function),
            ("\\bmacro_rules!", .keyword),
            // Words that are names anywhere else.
            ("\\b(?:always|canceled|panics_only_if|spec|total_if)(?=\\*?\\s+(?:[A-Za-z_]\\w*\\s+)?\\{)", .keyword),
            (
                "\\b(?:asm(?=[ \\t]+fn\\b)|safe(?=[ \\t]+(?:fn|static|asm)\\b)|finally(?=\\s*\\{)|union(?=[ \\t]+[A-Z])"
                    + "|level(?=[ \\t]+[a-z]\\w*[ \\t]*[,>])|logic(?=[ \\t]+[a-z]\\w*)|pin(?=[ \\t]+(?:const|mut|self|[A-Z])))\\b", .keyword
            ),
            ("'[A-Za-z_]\\w*\\b(?!')", .attribute),
            ("#!?\\[(?:[^\\[\\]\"]|\"(?:[^\"\\\\]|\\\\.)*\"|\\[[^\\[\\]]*\\])*\\]", .attribute),
        ]
        // Inside a contract Rust's words mean nothing: its names are plain again, then AnTT's rules paint.
        return rust + [(contract + "[A-Za-z_][\\w'-]*", .identifier)] + anttTerm.map { (contract + $0.0, $0.1) }
            + [(contract + "--(?<![^\\s(){},;]--)[^\\n}]*", .comment), (contract + nestedBlock("{-", "-}").0, .comment)]
    }()
}
