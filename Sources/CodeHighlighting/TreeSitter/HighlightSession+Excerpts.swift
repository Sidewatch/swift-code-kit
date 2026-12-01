//
//  HighlightSession+Excerpts.swift
//  CodeHighlighting
//
//  Lines of a file coloured from a session's parsed tree, for excerpts that step through one file.
//
//  Created by David Sherlock on 12/1/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import AppKit

extension HighlightSession {
    /// Lines of `text` coloured from this session's tree, as they read in the whole file, for
    /// excerpts of a file shown one after another (a search's hits). Parse `text` first with
    /// ``warmUp(text:completion:)``, off the main thread: each call then costs only the query over
    /// the lines asked for, however deep in the file they are. Without a tree the session parses
    /// `text` here, on the main thread, as ``highlight(in:text:clip:)`` does.
    ///
    /// - Parameters:
    ///   - text: exactly the text the session parsed.
    ///   - lines: 0-based line ranges, ascending and not overlapping. Lines past the end are
    ///     dropped. Lines are split as `String.enumerateLines` splits them.
    ///   - attributes: what every character starts with (the font, the plain text colour).
    /// - Returns: for each range, its lines' contents without their terminators.
    @MainActor
    public func highlightedLines(of text: String, in lines: [ClosedRange<Int>], attributes: [NSAttributedString.Key: Any])
        -> [[NSAttributedString]]
    {
        let spans = ExcerptLines.spans(of: text as NSString, through: lines.map(\.upperBound).max() ?? -1)
        let kept = lines.map { ExcerptLines.clamp($0, count: spans.count) }
        guard kept.contains(where: { $0 != nil }) else { return lines.map { _ in [] } }
        let storage = NSTextStorage(string: text, attributes: attributes)
        storage.beginEditing()
        for range in kept.compactMap({ $0 }) {
            highlight(in: storage, text: text, clip: ExcerptLines.characters(of: range, spans: spans, from: 0))
        }
        storage.endEditing()
        return kept.map { range in range.map { ExcerptLines.lines($0, of: storage, spans: spans, from: 0) } ?? [] }
    }
}
