//
//  SOMLOutline.swift
//  CodeHighlighting
//
//  The outline of a SOML file: its keys, nested as its objects nest.
//
//  Created by David Sherlock on 12/22/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

/// The outline of a SOML file: every key of an object, holding its value to the value's end, to three levels
/// like the other data formats. One pass over the text that reads tokens as the specification's grammar does, so
/// a `note:` in a block string, in a comment or in an array of strings is not a key. SOML gives indentation no
/// meaning, so none is read.
enum SOMLOutline {
    /// How deep the outline goes.
    static let maxDepth = 3

    static func symbols(in text: String, maxDepth: Int = maxDepth) -> [Symbol] {
        let ns = text as NSString
        var scanner = Scanner(ns, maxDepth: maxDepth)
        return scanner.run()
    }

    /// The pass: a cursor over the text's UTF-16 units, the brackets open around it and the keys waiting for
    /// their value to end.
    private struct Scanner {
        private let ns: NSString
        private let units: [unichar]
        private let lines: OutlineLines
        private let maxDepth: Int
        private var at = 0
        /// The brackets open here, innermost last: true for an object's. The top level is an object without any.
        private var objects: [Bool] = []
        /// The keys whose value has not ended: the bracket depth each stands at, its symbol (nil below the depth).
        private var pending: [(depth: Int, symbol: Int?)] = []
        /// Whether a `:` was just read, so the next token is a value whatever follows it.
        private var expectsValue = false
        private var out: [Symbol] = []

        init(_ ns: NSString, maxDepth: Int) {
            self.ns = ns
            self.maxDepth = maxDepth
            var units = [unichar](repeating: 0, count: ns.length)
            ns.getCharacters(&units, range: NSRange(location: 0, length: ns.length))
            self.units = units
            lines = OutlineLines(ns)
        }

        mutating func run() -> [Symbol] {
            while at < units.count {
                switch units[at] {
                case 0x20, 0x09, 0x0A, 0x0D, 0x2C: at += 1  // space, line break, comma
                case 0x23: skipLine()  // #
                case 0x2F where unit(at + 1) == 0x2A: skipBlockComment()
                case 0x7B, 0x5B:  // { [
                    objects.append(units[at] == 0x7B)
                    expectsValue = false
                    at += 1
                case 0x7D, 0x5D:  // } ]
                    if !objects.isEmpty { objects.removeLast() }
                    at += 1
                    endValue()
                case 0x27, 0x22: token(end: stringEnd(), quoted: true)  // ' "
                default: token(end: wordEnd(), quoted: false)
                }
            }
            while !pending.isEmpty { close(pending.removeLast(), end: units.count) }
            return out
        }

        private func unit(_ index: Int) -> unichar { index < units.count ? units[index] : 0 }

        /// Reads the token up to `end`: a key when an object expects one and a `:` follows directly, else a value.
        private mutating func token(end: Int, quoted: Bool) {
            let start = at
            at = max(end, start + 1)
            guard !expectsValue, objects.last ?? true, unit(at) == 0x3A else { return endValue() }
            let range = NSRange(location: start, length: at - start)
            var symbol: Int?
            if pending.count < maxDepth {
                let source = ns.substring(with: range)
                out.append(
                    Symbol(
                        name: quoted ? Self.unquoted(source) : source, kind: .property, range: range, line: lines.index(of: start) + 1))
                symbol = out.count - 1
            }
            pending.append((objects.count, symbol))
            expectsValue = true
            at += 1
        }

        /// Ends the key whose value ends here.
        private mutating func endValue() {
            expectsValue = false
            if let last = pending.last, last.depth == objects.count { close(pending.removeLast(), end: at) }
        }

        /// Gives a key its scope: from its line's start, or from itself when something precedes it there.
        private mutating func close(_ key: (depth: Int, symbol: Int?), end: Int) {
            guard let index = key.symbol else { return }
            let symbol = out[index]
            var start = symbol.range.location
            while start > 0, units[start - 1] == 0x20 || units[start - 1] == 0x09 { start -= 1 }
            if start > 0, units[start - 1] != 0x0A { start = symbol.range.location }
            out[index] = Symbol(
                name: symbol.name, kind: symbol.kind, range: symbol.range, line: symbol.line,
                scopeRange: NSRange(location: start, length: end - start))
        }

        private mutating func skipLine() { while at < units.count, units[at] != 0x0A { at += 1 } }

        private mutating func skipBlockComment() {
            at += 2
            while at < units.count, !(units[at] == 0x2A && unit(at + 1) == 0x2F) { at += 1 }
            at = min(at + 2, units.count)
        }

        /// The end of a bare token. A key ends at its `:`; a value runs through it (`14:00:00Z`).
        private func wordEnd() -> Int {
            let isKey = !expectsValue && (objects.last ?? true)
            var end = at
            while end < units.count {
                switch units[end] {
                case 0x20, 0x09, 0x0A, 0x0D, 0x2C, 0x23, 0x2F, 0x7B, 0x7D, 0x5B, 0x5D, 0x27, 0x22: return end
                case 0x3A where isKey: return end
                default: end += 1
                }
            }
            return end
        }

        /// The end of the string that opens here: on its line, or for a run of three or more quotes at the first
        /// line that opens with a run of the same length.
        private func stringEnd() -> Int {
            let quote = units[at]
            var run = 0
            while unit(at + run) == quote { run += 1 }
            if run >= 3 { return blockEnd(quote, run) }
            var end = at + 1
            while end < units.count, units[end] != quote, units[end] != 0x0A {
                if quote == 0x22, units[end] == 0x5C { end += 1 }
                end += 1
            }
            return min(unit(end) == quote ? end + 1 : end, units.count)
        }

        private func blockEnd(_ quote: unichar, _ run: Int) -> Int {
            var end = at + run
            while end < units.count {
                while end < units.count, units[end] != 0x0A { end += 1 }
                end += 1
                while unit(end) == 0x20 || unit(end) == 0x09 { end += 1 }
                var closing = 0
                while unit(end + closing) == quote { closing += 1 }
                if closing == run { return end + run }
            }
            return units.count
        }

        /// A quoted key's text, its escapes read when it is an escaped string.
        private static func unquoted(_ source: String) -> String {
            let inner = source.dropFirst().dropLast(source.count > 1 && source.last == source.first ? 1 : 0)
            guard source.first == "\"", inner.contains("\\") else { return String(inner) }
            var name = ""
            var rest = inner
            while let character = rest.popFirst() {
                guard character == "\\", let escape = rest.popFirst() else { name.append(character); continue }
                switch escape {
                case "n": name.append("\n")
                case "t": name.append("\t")
                case "u":
                    let digits = rest.dropFirst().prefix { $0 != "}" }
                    if let value = UInt32(digits, radix: 16), let scalar = Unicode.Scalar(value) { name.unicodeScalars.append(scalar) }
                    rest = rest.dropFirst(digits.count + 2)
                default: name.append(escape)
                }
            }
            return name
        }
    }
}
