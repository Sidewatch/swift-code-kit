//
//  MutableTree+Runaway.swift
//  CodeHighlighting
//
//  Whether a tree is one a query would take seconds to read.
//
//  Created by David Sherlock on 28/12/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation
import SwiftTreeSitter

extension MutableTree {
    /// Whether a query over this tree would run away. For every token a query looks along its later siblings for a named
    /// one. The parser's error nodes are the only ones with any number of children side by side, so one that holds tens of
    /// thousands of brackets and no name between them costs the square of that: 30 s for 100,000 of them. Such a tree is
    /// not queried, and its text stays uncoloured. Worked out once per tree.
    var isRunaway: Bool {
        if let known = objc_getAssociatedObject(self, Self.runawayKey) as? Bool { return known }
        let answer = rootNode.map(Self.isRunaway) ?? false
        objc_setAssociatedObject(self, Self.runawayKey, answer, .OBJC_ASSOCIATION_RETAIN)
        return answer
    }

    /// The associated object's key: an address of its own, never read through.
    private nonisolated(unsafe) static let runawayKey = UnsafeRawPointer(UnsafeMutablePointer<UInt8>.allocate(capacity: 1))

    /// The most sibling steps a query may take inside one error node: about a quarter of a second.
    private static let mostSiblingSteps = 40_000_000

    /// The most nodes looked at for an error node. A tree without an error is answered by its root alone.
    private static let mostNodesLooked = 20_000

    /// Looks for a runaway error node through the nodes that hold an error, the widest levels first.
    private static func isRunaway(_ root: Node) -> Bool {
        guard root.hasError else { return false }
        var level = [root]
        var looked = 0
        while !level.isEmpty {
            var next: [Node] = []
            for node in level {
                if node.nodeType == "ERROR", siblingSteps(in: node) > mostSiblingSteps { return true }
                let cursor = node.treeCursor
                guard cursor.goToFirstChild() else { continue }
                repeat {
                    looked += 1
                    if looked > mostNodesLooked { return false }
                    if let child = cursor.currentNode, child.hasError, child.childCount > 0 { next.append(child) }
                } while cursor.gotoNextSibling()
            }
            level = next
        }
        return false
    }

    /// The sibling steps a query would take over `node`'s children: each run without a named node costs half its square.
    private static func siblingSteps(in node: Node) -> Int {
        let unnamed = node.childCount - node.namedChildCount
        guard unnamed * unnamed / 2 > mostSiblingSteps else { return 0 }
        let cursor = node.treeCursor
        guard cursor.goToFirstChild() else { return 0 }
        var steps = 0
        var run = 0
        repeat {
            if cursor.currentNode?.isNamed == true {
                steps += run * run / 2
                run = 0
            } else {
                run += 1
            }
        } while cursor.gotoNextSibling()
        return steps + run * run / 2
    }
}
