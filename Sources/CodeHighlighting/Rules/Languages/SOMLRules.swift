//
//  SOMLRules.swift
//  CodeHighlighting
//
//  The regex rule table for SOML.
//
//  Created by David Sherlock on 12/22/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

/// SOML (the draft specification v0.1 at github.com/soml-lang/soml): `#` and `/* */` comments; a key, bare or quoted, as a property wherever its `:` follows it directly, so `404:` and
/// `true:` are keys; literal `'…'` and escaped `"…"` strings on one line; block strings between runs of three or
/// more quotes, ending at the first line that opens with a run of exactly that length; and the scalars, each
/// only where it stands whole: ints (`_` separators, `0xFF`, `0o644`, `0b1010`), floats, `infinity`, dates,
/// instants, durations (`1h30m`), `true`, `false` and `null`. A malformed scalar (`0xff`, `01`) stays plain,
/// as in SOML's own editor grammar.
extension RuleTables {
    static let soml: [(String, TokenKind)] = {
        let int = "(?:0|[1-9](?:_?\\d)*)"
        let digits = "\\d(?:_?\\d)*"
        let date = "\\d{4}-\\d{2}-\\d{2}"
        let instant = date + "T\\d{2}:\\d{2}:\\d{2}(?:\\.\\d{1,9})?(?:Z|[+-]\\d{2}:\\d{2})"
        let duration = "-?(?:\(int)(?:\\.\(digits))?(?:h|ms|m|s|us|ns))+"
        let exponent = "e(?:0|-?[1-9](?:_?\\d)*)"
        let float = "-?\(int)(?:\\.\(digits)(?:\(exponent))?|\(exponent))|-?infinity"
        let radix = "0x[\\dA-F](?:_?[\\dA-F])*|0o[0-7](?:_?[0-7])*|0b[01](?:_?[01])*"
        // A value starts after a space or an opening mark, and ends before a space, a closing mark or a comment.
        let starts = "(?<![^\\s,\\[{:/])"
        let ends = "(?=[\\s,\\]}#/]|$)"

        return [
            ("[\\w-](?<![^\\s{,/][\\w-])[\\w-]*(?=:)", .property),
            ("(?=[-\\di])\(starts)(?:\(instant)|\(date)|\(duration)|\(float)|\(radix)|-?\(int))\(ends)", .number),
            ("(?=[tfn])\(starts)(?:true|false|null)\(ends)", .number),
            (somlScope(.key) + somlLine, .property),
            (somlScope(.value) + somlLiteralBlock, .string),
            (somlScope(.value) + somlEscapedBlock, .string),
            (somlScope(.value) + somlLine, .string),
        ]
    }()

    /// SOML's comments, each only where one opens: `'#a': 1` is a key. A line comment ends at a line feed alone.
    static let somlLineComment: (String, TokenKind) = (somlScope(.comment) + somlHash, .comment)
    static let somlBlockComment: (String, TokenKind) = (somlScope(.comment) + blockComment.0, .comment)

    // MARK: Strings and comments

    private static let somlHash = "#[^\\n]*"
    /// A string on one line, literal or escaped.
    private static let somlLine = "(?:'[^'\\n]*'|\"(?:[^\"\\\\\\n]|\\\\.)*\")"
    // The run of quotes is a named group: a scope joins these patterns, where a number would shift.
    private static let somlLiteralBlock = "(?<literal>'{3,})[^'\\n]*(?=\\n)[\\s\\S]*?\\n[ \\t]*\\k<literal>(?!')"
    private static let somlEscapedBlock = "(?<escaped>\"{3,})[^\"\\n]*(?=\\n)[\\s\\S]*?\\n[ \\t]*\\k<escaped>(?!\")"

    /// What a quote or a comment mark can open.
    private enum SOMLPiece: CaseIterable { case comment, key, value }

    /// The scope of every `piece`. One scan reads comments, quoted keys and string values in order and steps over
    /// the other two, so a mark inside one never opens another, whatever a key or a value holds.
    private static func somlScope(_ piece: SOMLPiece) -> String {
        func pattern(_ piece: SOMLPiece) -> String {
            switch piece {
            case .comment: return "(?:\(somlHash)|\(blockComment.0))"
            case .key: return somlLine + "(?=:)"
            case .value: return "(?:\(somlLiteralBlock)|\(somlEscapedBlock)|\(somlLine)(?!:))"
            }
        }
        return RuleScope.marker(
            steppingOver: SOMLPiece.allCases.filter { $0 != piece }.map(pattern), regions: pattern(piece), within: 16_384)
    }
}
