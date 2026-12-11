//
//  ExcerptLineIndex.swift
//  CodeHighlighting
//
//  Where every line of a text starts and ends, found once.
//
//  Created by David Sherlock on 12/11/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

/// Where every line of a text starts and ends, split as Foundation splits lines, found once so that
/// an ``ExcerptSource`` hands out any of its lines without reading the text before them again.
/// Build it with ``init(text:)``, off the main thread for a large file.
public struct ExcerptLineIndex: Sendable {
    /// Each line's whole range (terminator included) and its contents (terminator excluded), in UTF-16 units.
    let spans: [ExcerptLines.Span]

    init(spans: [ExcerptLines.Span]) {
        self.spans = spans
    }
}
