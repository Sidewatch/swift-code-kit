//
//  FenceTagTests.swift
//  CodeLanguageTests
//
//  A fence tag names a language by its name or its extension.
//
//  Created by David Sherlock on 10/21/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import XCTest
@testable import CodeLanguage

/// `Language(fenceTag:)`.
final class FenceTagTests: XCTestCase {
    func testATagIsALanguageNameOrAnExtension() {
        XCTAssertEqual(Language(fenceTag: "python"), .python, "a name the extension map does not have")
        XCTAssertEqual(Language(fenceTag: "rust"), .rust)
        XCTAssertEqual(Language(fenceTag: "py"), .python, "an extension")
        XCTAssertEqual(Language(fenceTag: " JavaScript "), .javascript, "trimmed, any case")
        XCTAssertEqual(Language(fenceTag: "python title=\"a.py\""), .python, "the first word only")
        XCTAssertEqual(Language(fenceTag: "ts{.numbered}"), .typescript)
        XCTAssertEqual(Language(fenceTag: "{.php}"), .php, "Pandoc's class")
        XCTAssertEqual(Language(fenceTag: "{ .python .numberLines }"), .python)
    }

    func testTheOtherNamesPeopleWriteAreRead() {
        for (tag, language) in [
            ("golang", Language.go), ("shell", .bash), ("console", .bash), ("shell-session", .bash), ("docker", .dockerfile),
            ("C#", .csharp), ("f#", .fsharp), ("c++", .cpp), ("objective-c", .objectivec), ("objc", .objectivec), ("python3", .python),
            ("pycon", .python), ("node", .javascript), ("postgresql", .plpgsql), ("pwsh", .powershell), ("dos", .batch),
            ("apache", .apacheconf), ("viml", .vimscript), ("emacs-lisp", .elisp), ("html5", .html),
        ] { XCTAssertEqual(Language(fenceTag: tag), language, tag) }
    }

    func testWhatASiteAddsToTheNameIsNotPartOfIt() {
        XCTAssertEqual(Language(fenceTag: "rust,no_run"), .rust, "rustdoc's attributes")
        XCTAssertEqual(Language(fenceTag: "js:src/app.js"), .javascript, "a file's name")
        XCTAssertEqual(Language(fenceTag: "ts{1,3-5}"), .typescript, "highlighted lines")
        XCTAssertEqual(Language.fenceName("Console title=x"), "console")
        XCTAssertNil(Language.fenceName("{note}"))
    }

    func testATagNamingNothingIsNil() {
        XCTAssertNil(Language(fenceTag: ""))
        XCTAssertNil(Language(fenceTag: "notalanguage"))
        XCTAssertNil(Language(fenceTag: "{note}"), "a directive, not a class")
        XCTAssertNil(Language(fenceTag: "{#php .notalanguage}"), "an id is no language")
        XCTAssertNil(Language(fenceTag: "plaintext"), "plain text is no language to colour")
    }
}
