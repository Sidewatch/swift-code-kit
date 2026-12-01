//
//  ExcerptLines.swift
//  CodeHighlighting
//
//  The line arithmetic behind the excerpt highlighters: a file's lines as ranges, the context
//  read before an excerpt, and which excerpts share a parse.
//
//  Created by David Sherlock on 12/1/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import AppKit

/// The line arithmetic behind the excerpt highlighters (``CodeHighlighter/highlightedLines(of:in:attributes:contextLimit:)``,
/// ``HighlightSession/highlightedLines(of:in:attributes:)``).
enum ExcerptLines {
    /// A line's whole range (terminator included) and its contents (terminator excluded).
    typealias Span = (line: NSRange, contents: NSRange)

    /// The first `last + 1` lines of `ns` (fewer when it has fewer), split as Foundation splits lines.
    static func spans(of ns: NSString, through last: Int) -> [Span] {
        var spans: [Span] = []
        var location = 0
        while spans.count <= last, location < ns.length {
            var lineEnd = 0
            var contentsEnd = 0
            ns.getLineStart(nil, end: &lineEnd, contentsEnd: &contentsEnd, for: NSRange(location: location, length: 0))
            spans.append(
                (NSRange(location: location, length: lineEnd - location), NSRange(location: location, length: contentsEnd - location)))
            location = lineEnd
        }
        return spans
    }

    /// One parse: where its text starts, and the ranges (with their index among those asked for) it colours.
    typealias Group = (start: Int, ranges: [(index: Int, range: ClosedRange<Int>)])

    /// The ranges gathered into parses: a range joins the parse before it while it starts within
    /// twice `limit` of that parse's start, so no parse reads more than that plus its last range.
    static func groups(_ ranges: [ClosedRange<Int>?], spans: [Span], limit: Int) -> [Group] {
        var groups: [Group] = []
        for (index, range) in ranges.enumerated() {
            guard let range else { continue }
            let location = spans[range.lowerBound].line.location
            if let last = groups.indices.last, location - groups[last].start <= 2 * max(0, limit) {
                groups[last].ranges.append((index, range))
            } else {
                groups.append((contextStart(spans, before: range.lowerBound, limit: limit), [(index, range)]))
            }
        }
        return groups
    }

    /// The characters of lines `range`, from the start of its first line to the end of its last
    /// line's contents, counted from `start`.
    static func characters(of range: ClosedRange<Int>, spans: [Span], from start: Int) -> NSRange {
        let location = spans[range.lowerBound].line.location
        return NSRange(location: location - start, length: NSMaxRange(spans[range.upperBound].contents) - location)
    }

    /// `range` cut to the `count` lines there are; nil when none of it is.
    static func clamp(_ range: ClosedRange<Int>, count: Int) -> ClosedRange<Int>? {
        let lower = max(0, range.lowerBound)
        let upper = min(count - 1, range.upperBound)
        return lower <= upper ? lower...upper : nil
    }

    /// Where the highlighted text starts: the file's start, or, when that is more than `limit`
    /// units before line `first`, the first line that starts within `limit` of it.
    static func contextStart(_ spans: [Span], before first: Int, limit: Int) -> Int {
        let target = spans[first].line.location
        guard target > limit else { return 0 }
        let floor = target - max(0, limit)
        var low = 0
        var high = first
        while low < high {
            let mid = (low + high) / 2
            if spans[mid].line.location < floor { low = mid + 1 } else { high = mid }
        }
        return spans[low].line.location
    }

    /// Lines `range` of `storage`, whose text starts at `start` in the file, each without its terminator.
    static func lines(_ range: ClosedRange<Int>, of storage: NSAttributedString, spans: [Span], from start: Int) -> [NSAttributedString] {
        range.map {
            storage.attributedSubstring(from: NSRange(location: spans[$0].contents.location - start, length: spans[$0].contents.length))
        }
    }
}
