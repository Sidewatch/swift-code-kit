//
//  GitignoreRules.swift
//  CodeHighlighting
//
//  The regex rule table for Gitignore.
//
//  Created by David Sherlock on 9/5/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

/// The regex rule table for Gitignore, and every file written in its pattern syntax (`.dockerignore`, `.distignore`,
/// `.npmignore`…), by git's own rules (`man gitignore`, PATTERN FORMAT): a comment is a line whose FIRST glyph is `#`
/// (its own comment rule, `exactLineComment`), so `foo#bar` and an escaped `\#name` are patterns; `!` as the first
/// glyph re-includes what the pattern matches; a `/` at a pattern's start anchors it to the file's folder and one at
/// its end matches folders only; `*`, `**`, `?` and `[…]` (with POSIX classes such as `[[:digit:]]`) are wildcards; a
/// backslash makes the next glyph literal (`\#`, `\!`, `\*`, `\ ` for a kept trailing space).
/// Later rules repaint earlier ones; comments paint last.
extension RuleTables {
    static let gitignore: [(String, TokenKind)] = [
        ("^!", .keyword),
        ("^!?/|/(?=[ \\t]*$)", .keyword),
        ("\\*\\*|\\*|\\?", .type),
        ("\\[(?:\\[:[a-z]+:\\]|[^\\]])*\\]", .type),
        ("\\\\.", .string),
    ]
}
