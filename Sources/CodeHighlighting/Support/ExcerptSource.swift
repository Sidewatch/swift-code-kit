//
//  ExcerptSource.swift
//  CodeHighlighting
//
//  A file kept to show many excerpts of: copied and indexed once, its lines coloured as they are asked for.
//
//  Created by David Sherlock on 12/11/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import AppKit

/// A file kept to show many excerpts of, one after another: a search's hits, then more of the lines
/// around one as its reader scrolls.
///
/// ``HighlightSession/highlightedLines(of:in:attributes:)`` finds the file's lines and copies the
/// whole text into a storage on every call, which is a cost per excerpt that grows with the file.
/// A source does both once: the lines are found when the ``ExcerptLineIndex`` is built (off the main
/// thread), the text is copied at the first excerpt, and every excerpt after that costs the query
/// over its own lines, however large the file and however deep the lines.
///
/// The lines are coloured from the session's tree when it has one. Until then, and for a language
/// with no grammar, they are coloured by `fallback`, which reads a bounded stretch of text before
/// them (``CodeHighlighter/highlightedLines(of:in:attributes:contextLimit:)``); the text is never
/// parsed here on the main thread. Parse it first with ``HighlightSession/warmUp(text:completion:)``.
/// A host that will not wait for that parse shows ``plainLines(_:)`` meanwhile, which asks nothing of
/// either.
@MainActor
public final class ExcerptSource {
    /// The file's text: exactly what `session` parsed.
    public let text: String
    /// Where its lines are.
    public let index: ExcerptLineIndex
    /// The session whose tree colours the lines; nil for a language with no grammar.
    public let session: HighlightSession?
    private let fallback: any CodeHighlighter
    private let contextLimit: Int
    private var attributes: [NSAttributedString.Key: Any]
    /// The whole text, coloured where lines have been asked for; made at the first excerpt from the tree.
    private var storage: NSTextStorage?
    /// How many times the text has been copied into a storage.
    private(set) var copies = 0

    /// - Parameters:
    ///   - text: the whole file.
    ///   - index: `text`'s lines (``ExcerptLineIndex/init(text:)``).
    ///   - session: the session that parses `text`, or nil.
    ///   - fallback: colours the lines while there is no tree.
    ///   - attributes: what every character starts with (the font, the plain text colour).
    ///   - contextLimit: the most text, in UTF-16 units, `fallback` reads before an excerpt.
    public init(
        text: String, index: ExcerptLineIndex, session: HighlightSession?, fallback: any CodeHighlighter,
        attributes: [NSAttributedString.Key: Any], contextLimit: Int = 262_144
    ) {
        self.text = text
        self.index = index
        self.session = session
        self.fallback = fallback
        self.attributes = attributes
        self.contextLimit = contextLimit
    }

    /// How many lines the file has.
    public var lineCount: Int { index.count }

    /// Whether lines asked for now are coloured from the session's tree.
    public var readsFromTree: Bool { session?.hasTree == true }

    /// Lines `range` of the file (numbered from 0), each without its terminator, coloured as they read in
    /// the whole file. Lines the file does not have are left out.
    public func lines(_ range: ClosedRange<Int>) -> [NSAttributedString] {
        guard let kept = ExcerptLines.clamp(range, count: index.count) else { return [] }
        guard let session, session.hasTree else {
            return fallback.highlightedLines(
                of: text as NSString, spans: index.spans, in: [kept], attributes: attributes, contextLimit: contextLimit)[0]
        }
        let storage = colouredCopy()
        storage.beginEditing()
        session.highlight(in: storage, text: text, clip: ExcerptLines.characters(of: kept, spans: index.spans, from: 0))
        storage.endEditing()
        return ExcerptLines.lines(kept, of: storage, spans: index.spans, from: 0)
    }

    /// Lines `range` of the file uncoloured: their text in the attributes every character starts with, and
    /// nothing asked of the session or of `fallback`. For showing a file at once while its tree is still being
    /// parsed off the main thread; ``lines(_:)`` gives them coloured once it is. Lines the file does not have
    /// are left out.
    public func plainLines(_ range: ClosedRange<Int>) -> [NSAttributedString] {
        guard let kept = ExcerptLines.clamp(range, count: index.count) else { return [] }
        let whole = colouredCopy().string as NSString
        return kept.map { NSAttributedString(string: whole.substring(with: index.spans[$0].contents), attributes: attributes) }
    }

    /// Starts again with other attributes (another font, another theme's plain colour): every line asked
    /// for from here on is coloured afresh.
    public func restart(attributes: [NSAttributedString.Key: Any]) {
        self.attributes = attributes
        storage = nil
    }

    private func colouredCopy() -> NSTextStorage {
        if let storage { return storage }
        let fresh = NSTextStorage(string: text, attributes: attributes)
        storage = fresh
        copies += 1
        return fresh
    }
}
