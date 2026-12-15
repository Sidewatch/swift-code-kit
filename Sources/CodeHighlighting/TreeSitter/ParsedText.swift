//
//  ParsedText.swift
//  CodeHighlighting
//
//  A text and its syntax tree, as they were at one moment.
//
//  Created by David Sherlock on 12/15/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import SwiftTreeSitter

/// A ``HighlightSession``'s tree and the text it was parsed from, for work on another thread.
public struct ParsedText: Sendable {
    /// The syntax tree of ``units``. Its byte offsets are twice a UTF-16 index.
    public let tree: Tree
    /// The text, as UTF-16 units.
    public let units: [UInt16]
}
