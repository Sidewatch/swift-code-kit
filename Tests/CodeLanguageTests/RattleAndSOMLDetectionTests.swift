//
//  RattleAndSOMLDetectionTests.swift
//  CodeLanguageTests
//
//  SOML, Rattle and AnTT, each detected from its extension and commented in its own way.
//
//  Created by David Sherlock on 12/22/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import XCTest

@testable import CodeLanguage

final class RattleAndSOMLDetectionTests: XCTestCase {
    func testEachIsItsOwnLanguage() {
        XCTAssertEqual(Language.detect(filename: "config.soml"), .soml)
        XCTAssertEqual(Language.detect(filename: "lib.rt"), .rattle)
        XCTAssertEqual(Language.detect(filename: "Lib.antt"), .antt)
        XCTAssertEqual(Language.detect(filename: "checker.core.antt"), .antt)
        XCTAssertEqual(Language.detect(filename: "lib.rs"), .rust, "a .rs file stays Rust")
    }

    func testTheirComments() {
        XCTAssertEqual(Language.soml.lineCommentToken, "#")
        XCTAssertEqual(Language.rattle.lineCommentToken, "//")
        XCTAssertEqual(Language.antt.lineCommentToken, "--")
        XCTAssertEqual(Language.soml.blockComment?.open, "/*")
        XCTAssertEqual(Language.antt.blockComment?.close, "-}")
    }

    func testAMarkdownFenceNamesThem() {
        XCTAssertEqual(Language(fenceTag: "soml"), .soml)
        XCTAssertEqual(Language(fenceTag: "rattle"), .rattle)
        XCTAssertEqual(Language(fenceTag: "antt"), .antt)
    }
}
