//
//  HighlightedHTML.swift
//  CodeHighlighting
//
//  Code as coloured HTML through the same three tiers the editor paints with.
//
//  Created by David Sherlock on 9/24/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import AppKit
import AppKitViews
import CodeLanguage

/// `code` as HTML for the inside of a `<code>` or a table cell, coloured the way the editor
/// colours it: the same three tiers in the same order (tree-sitter grammar, single-file-component
/// splitter, regex rule tables). Escaped, one `<span>` per colour run, none for default text.
/// Prefer this to ``TreeSitterHighlighter/highlightedHTML(_:language:)``, which answers nil for a
/// language without a grammar (SCSS, Less, Terraform…).
public enum HighlightedHTML {
    /// The HTML for `code` as `language`, coloured with `colors` (the highlighter's installed
    /// provider by default — a tree-sitter grammar reads that one whatever is passed).
    @MainActor
    public static func render(_ code: String, language: Language, colors: TokenColorProviding = HighlightTheme.colors) -> String {
        spans(of: highlighted(code, language: language, colors: colors), from: 0, fallback: colors.foreground)
    }

    /// `code` painted through the first tier that has `language`.
    @MainActor
    private static func highlighted(_ code: String, language: Language, colors: TokenColorProviding) -> NSTextStorage {
        let font = NSFont.mono(12)
        let storage = NSTextStorage(string: code, attributes: [.font: font, .foregroundColor: colors.foreground])
        storage.beginEditing()
        let full = NSRange(location: 0, length: storage.length)
        if let tree = TreeSitterHighlighter(language: language) {
            tree.highlight(storage, in: full)
        } else if let component = EmbeddedMarkupHighlighter(language: language, colors: colors) {
            component.highlight(storage, in: full)
        } else {
            SyntaxHighlighter(language: language, colors: colors).highlight(storage, in: full)
        }
        storage.endEditing()
        return storage
    }

    /// The HTML for a piece of `language` shown on its own (a Markdown fence, a comment's example), as ``render(_:language:colors:)``
    /// otherwise. PHP is the one that differs: a file is text until its `<?php`, so a piece written without one would be
    /// coloured as text, all of it plain. It is read as if the tag came before it, and the tag is not in what comes back.
    /// Not for a whole file: a `.php` file with no tag IS text.
    @MainActor
    public static func renderSnippet(_ code: String, language: Language, colors: TokenColorProviding = HighlightTheme.colors) -> String {
        guard language == .php, !opensPHP(code) else { return render(code, language: language, colors: colors) }
        let opener = "<?php "
        let storage = highlighted(opener + code, language: language, colors: colors)
        return spans(of: storage, from: (opener as NSString).length, fallback: colors.foreground)
    }

    /// A Markdown fence's code as its tag says to read it, or nil for a tag that names no language: a piece of that
    /// language (``renderSnippet(_:language:colors:)``), except that a session pasted from a terminal (`console`,
    /// `pycon`…) is commands and what they printed, and only what follows a prompt is code.
    @MainActor
    public static func renderFence(_ code: String, tag: String, colors: TokenColorProviding = HighlightTheme.colors) -> String? {
        guard let language = Language(fenceTag: tag) else { return nil }
        guard let prompt = Language.fenceName(tag).flatMap({ sessionPrompts[$0] }),
            code.range(of: prompt, options: .regularExpression) != nil
        else { return renderSnippet(code, language: language, colors: colors) }
        var out: [String] = []
        var command: (prompt: String, lines: [String])?  // the command being read, which a trailing backslash carries on
        func finish() {
            guard let done = command else { return }
            let html = renderSnippet(done.lines.joined(separator: "\n"), language: language, colors: colors)
            out.append(TreeSitterHighlighter.escapeHTML(done.prompt) + html)
            command = nil
        }
        for line in code.components(separatedBy: "\n") {
            if language == .bash, command?.lines.last?.hasSuffix("\\") == true {
                command?.lines.append(line)
                continue
            }
            finish()
            if let range = line.range(of: prompt, options: .regularExpression) {
                command = (String(line[range]), [String(line[range.upperBound...])])
            } else {
                out.append(TreeSitterHighlighter.escapeHTML(line))
            }
        }
        finish()
        return out.joined(separator: "\n")
    }

    /// The prompts of the sessions a fence can hold, by its name: `$`, `%` or `❯`, after a `user@host:~` if there is
    /// one, and Python's own. Not `#` or `>`: those start a comment and a tool's output as often.
    private static let sessionPrompts: [String: String] = {
        let shell = #"(?m)^[ \t]*(\([^)\s]+\) )?(\[?[\w.-]+@[\w.-]+[^$%❯\n]*)?[$%❯] "#, python = #"(?m)^[ \t]*(>>>|\.\.\.|In \[\d+\]:) "#
        return [
            "console": shell, "sh-session": shell, "shell-session": shell, "shellsession": shell, "terminal": shell,
            "pycon": python, "ipython": python,
        ]
    }()

    /// Whether `code` says for itself where its PHP starts: `<?php`, `<?=`, or the old `<?` before white space.
    /// An XML declaration (`<?xml`) in a string does not count.
    static func opensPHP(_ code: String) -> Bool {
        code.range(of: #"<\?(php\b|=|\s)"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// Which tier `render` paints `language` with.
    public static func tier(for language: Language) -> Tier {
        if TreeSitterHighlighter.supports(language) { return .treeSitter }
        if EmbeddedMarkupHighlighter.supports(language) { return .embeddedMarkup }
        return .regex
    }

    /// The three tiers, in the order they are tried.
    public enum Tier: Sendable, Equatable { case treeSitter, embeddedMarkup, regex }

    /// The storage's text as HTML: one span per colour RUN, not per token, so adjacent characters
    /// sharing a colour collapse into one element and the markup stays close to the code's size.
    /// Text in `fallback` gets no span — the surrounding element already carries that colour. `from` leaves out what
    /// comes before that UTF-16 offset.
    static func spans(of storage: NSTextStorage, from start: Int = 0, fallback: NSColor) -> String {
        let ns = storage.string as NSString
        var out = ""
        out.reserveCapacity(ns.length * 2)
        storage.enumerateAttribute(.foregroundColor, in: NSRange(location: start, length: ns.length - start)) { value, range, _ in
            let text = TreeSitterHighlighter.escapeHTML(ns.substring(with: range))
            let color = (value as? NSColor) ?? fallback
            if color == fallback { out += text } else { out += "<span style=\"color:\(color.hexString)\">\(text)</span>" }
        }
        return out
    }
}
