//
//  BloodDetectionTests.swift
//  CodeLanguageTests
//
//  Blood, detected from its extension, with the one comment form it has.
//
//  Created by David Sherlock on 12/31/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import XCTest

@testable import CodeLanguage

final class BloodDetectionTests: XCTestCase {
    func testItsFilesAndFence() {
        XCTAssertEqual(Language.detect(filename: "main.blood"), .blood)
        XCTAssertEqual(Language.detect(filename: "package.blood"), .blood)
        XCTAssertEqual(Language(fenceTag: "blood"), .blood)
    }

    func testItHasLineCommentsOnly() {
        XCTAssertEqual(Language.blood.lineCommentToken, "//")
        XCTAssertNil(Language.blood.blockComment)
    }
}
