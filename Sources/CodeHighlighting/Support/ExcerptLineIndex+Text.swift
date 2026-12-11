//
//  ExcerptLineIndex+Text.swift
//  CodeHighlighting
//
//  The index read from a text, and what it answers.
//
//  Created by David Sherlock on 12/11/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

extension ExcerptLineIndex {
    /// Reads every line of `text`: one pass over it, safe on any thread. The lines are the ones
    /// `String.enumerateLines` gives: a final terminator starts no further line, and an empty text has none.
    public init(text: String) {
        // A copy in UTF-16, so the pass reads a buffer and not a bridged string a unit at a time.
        let units = Array(text.utf16)
        let ns = units.withUnsafeBufferPointer { buffer -> NSString in
            guard let base = buffer.baseAddress else { return "" }
            return NSString(characters: base, length: buffer.count)
        }
        self.init(spans: ExcerptLines.spans(of: ns, through: .max - 1))
    }

    /// How many lines the text has.
    public var count: Int { spans.count }

    /// The length in UTF-16 units of line `line` (numbered from 0) without its terminator; 0 for a line there is not.
    public func length(ofLine line: Int) -> Int {
        spans.indices.contains(line) ? spans[line].contents.length : 0
    }
}
