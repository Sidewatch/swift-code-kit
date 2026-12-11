//
//  CodeHighlighter+Excerpts.swift
//  CodeHighlighting
//
//  Lines of a file coloured as they read in the whole file, for excerpts (a search hit and the
//  code around it).
//
//  Created by David Sherlock on 12/1/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import AppKit

extension CodeHighlighter {
    /// Lines of `text`, coloured as they read in the whole text, for showing excerpts of a file.
    ///
    /// An excerpt highlighted on its own loses what came before it: tree-sitter-php reads a slice
    /// without the file's `<?php` as inline HTML and colours none of it, and a slice that starts
    /// inside a block comment or a `<script>` reads wrongly in any language. So the highlighter is
    /// given the text from its start through the last line asked for, and colours only the lines
    /// asked for (one parse for many ranges). Text further than `contextLimit` UTF-16 units before
    /// a range is left out, and ranges far apart are parsed apart, so no parse reads more than
    /// twice `contextLimit` plus the range itself: a hit deep in a very large file stays cheap.
    ///
    /// - Parameters:
    ///   - text: the whole file.
    ///   - lines: 0-based line ranges, ascending and not overlapping. Lines past the end are
    ///     dropped. Lines are split as `String.enumerateLines` splits them.
    ///   - attributes: what every character starts with (the font, the plain text colour).
    ///   - contextLimit: the most text, in UTF-16 units, read before a range.
    /// - Returns: for each range, its lines' contents without their terminators.
    @MainActor
    public func highlightedLines(
        of text: String, in lines: [ClosedRange<Int>], attributes: [NSAttributedString.Key: Any], contextLimit: Int = 262_144
    ) -> [[NSAttributedString]] {
        let ns = text as NSString
        let spans = ExcerptLines.spans(of: ns, through: lines.map(\.upperBound).max() ?? -1)
        return highlightedLines(of: ns, spans: spans, in: lines, attributes: attributes, contextLimit: contextLimit)
    }

    /// The same, over lines already found (``ExcerptSource`` finds a file's once).
    @MainActor
    func highlightedLines(
        of ns: NSString, spans: [ExcerptLines.Span], in lines: [ClosedRange<Int>], attributes: [NSAttributedString.Key: Any],
        contextLimit: Int
    ) -> [[NSAttributedString]] {
        let kept = lines.map { ExcerptLines.clamp($0, count: spans.count) }
        var out: [[NSAttributedString]] = kept.map { _ in [] }
        for group in ExcerptLines.groups(kept, spans: spans, limit: contextLimit) {
            let start = group.start
            let end = NSMaxRange(spans[group.ranges.last!.range.upperBound].contents)
            let storage = NSTextStorage(string: ns.substring(with: NSRange(location: start, length: end - start)), attributes: attributes)
            let painted = group.ranges.map { ExcerptLines.characters(of: $0.range, spans: spans, from: start) }
            storage.beginEditing()
            highlight(storage, inRanges: painted)
            storage.endEditing()
            for (index, range) in group.ranges { out[index] = ExcerptLines.lines(range, of: storage, spans: spans, from: start) }
        }
        return out
    }
}
