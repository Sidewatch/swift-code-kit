//
//  SOMLOutlineTests.swift
//  CodeHighlightingTests
//
//  A SOML file's keys, nested by its brackets, and the same keys as SOML's own conformance suite.
//
//  Created by David Sherlock on 12/22/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation
import XCTest

@testable import CodeHighlighting

final class SOMLOutlineTests: XCTestCase {
    private func tree(_ text: String, maxDepth: Int = 3) -> [String] {
        var out: [String] = []
        func walk(_ nodes: [OutlineNode], _ depth: Int) {
            for node in nodes {
                out.append("\(depth):\(node.symbol.name)")
                walk(node.children, depth + 1)
            }
        }
        walk(OutlineTree.build(from: SOMLOutline.symbols(in: text, maxDepth: maxDepth)), 0)
        return out
    }

    func testKeysNestByBracketsNotByIndentation() {
        let soml = """
            name: 'api'
                port: 8080
            pool: {
            min: 2, max: 16
            nested: {deep: {deeper: 1}}
            }
            people: [{name: 'Ada'}, {name: 'Grace'}]
            after: true
            """
        XCTAssertEqual(
            tree(soml),
            [
                "0:name", "0:port", "0:pool", "1:min", "1:max", "1:nested", "2:deep", "0:people", "1:name", "1:name", "0:after",
            ])
    }

    func testProseCommentsAndInstantsHoldNoKeys() {
        let soml = """
            text:
            \t'''
            \tnote: prose
            \t'''
            # hash: 1
            /* block: 1 */
            at: 2026-09-19T14:00:00Z
            times: [2026-09-19T14:00:00Z, 'a: b']
            '#x: y': 1
            "caf\\u{e9}": 2
            """
        XCTAssertEqual(tree(soml), ["0:text", "0:at", "0:times", "0:#x: y", "0:café"])
    }

    func testAKeyHoldsItsValueToItsEnd() throws {
        let soml = "a: 1\npool: {\n\tmin: 2\n}\nz: 3\n"
        let pool = try XCTUnwrap(SOMLOutline.symbols(in: soml).first { $0.name == "pool" })
        XCTAssertEqual((soml as NSString).substring(with: try XCTUnwrap(pool.scopeRange)), "pool: {\n\tmin: 2\n}")
        XCTAssertEqual(pool.line, 2)
        XCTAssertEqual((soml as NSString).substring(with: pool.range), "pool")
    }

    func testUnfinishedTextIsReadToItsEnd() {
        for soml in ["a: {", "a: '", "a: \"\\", "a:", "a: '''\nb: 1", "'a", "/* a: 1", "}: 1", "a: {b: [", ":", "a: 'x\nb: 2"] {
            _ = SOMLOutline.symbols(in: soml)
        }
        XCTAssertEqual(tree("a: 'x\nb: 2"), ["0:a", "0:b"], "an unclosed string ends at its line's end")
    }

    /// Every valid case of SOML's conformance suite (github.com/soml-lang/soml, `conformance/`): the outline's keys
    /// are the expected value's keys. Skipped unless `SOML_CONFORMANCE` names a copy.
    func testTheConformanceSuitesKeys() throws {
        guard let path = ProcessInfo.processInfo.environment["SOML_CONFORMANCE"] else { throw XCTSkip("SOML_CONFORMANCE not set") }
        let root = URL(fileURLWithPath: path).appendingPathComponent("valid")
        let files = try XCTUnwrap(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)).compactMap { $0 as? URL }
        /// The keys of a tagged value, each with how many keys it stands under.
        func keys(_ value: Any, _ depth: Int) -> [String] {
            if let list = value as? [Any] { return list.flatMap { keys($0, depth) } }
            guard let object = value as? [String: Any] else { return [] }
            if object.count == 2, object["type"] is String, object["value"] is String { return [] }
            return object.flatMap { ["\(depth):\($0.key)"] + keys($0.value, depth + 1) }
        }
        var checked = 0
        // Two keys SOML keeps apart (one é composed, one not) are one key to Foundation's dictionary.
        let normalized = "unicode-normalization-distinct"
        for json in files where json.pathExtension == "json" && json.deletingPathExtension().lastPathComponent != normalized {
            let expected = keys(try JSONSerialization.jsonObject(with: Data(contentsOf: json)), 0).sorted()
            for suffix in ["soml", "canonical.soml", "formatted.soml"] {
                let file = json.deletingPathExtension().appendingPathExtension(suffix)
                guard let text = try? String(contentsOf: file, encoding: .utf8) else { continue }
                XCTAssertEqual(tree(text, maxDepth: .max).sorted(), expected, file.lastPathComponent)
                checked += 1
            }
        }
        XCTAssertGreaterThan(checked, 1_000)
    }
}
