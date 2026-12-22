//
//  SketchDetectionTests.swift
//  CodeLanguageTests
//
//  Processing and Arduino sketches, detected as the languages they are written in.
//
//  Created by David Sherlock on 12/22/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import XCTest
@testable import CodeLanguage

final class SketchDetectionTests: XCTestCase {
    func testAProcessingSketchIsJava() {
        for name in ["sketch.pde", "BouncingBall.PDE", "sketch.pde.bak"] {
            XCTAssertEqual(Language.detect(filename: name), .java, name)
        }
        XCTAssertEqual(Language(fenceTag: "pde"), .java)
    }

    func testAnArduinoSketchIsCPlusPlus() {
        for name in ["Blink.ino", "BLINK.INO", "Blink.ino.bak"] {
            XCTAssertEqual(Language.detect(filename: name), .cpp, name)
        }
        XCTAssertEqual(Language(fenceTag: "ino"), .cpp)
    }
}
