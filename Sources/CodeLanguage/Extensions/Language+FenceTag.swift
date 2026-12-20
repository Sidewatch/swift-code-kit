//
//  Language+FenceTag.swift
//  CodeLanguage
//
//  The language a Markdown code fence names.
//
//  Created by David Sherlock on 10/21/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

public extension Language {
    /// The language a Markdown fence's tag names (```` ```python ````), or nil when it names none: its name
    /// (``fenceName(_:)``) as a language (`python`, `rust`), as one of the other names people write (`golang`, `shell`,
    /// `c#`), and then as a file extension (`py`, `rs`, `ts`). A tag that only reaches plain text is nil, so the
    /// block stays plain.
    init?(fenceTag: String) {
        guard let name = Self.fenceName(fenceTag) else { return nil }
        if let named = Language(rawValue: name) ?? Self.fenceAliases[name], named != .plainText {
            self = named
            return
        }
        let detected = Language.detect(filename: "block." + name)
        guard detected != .plainText else { return nil }
        self = detected
    }

    /// The one word of a fence's tag that names its language, in lower case: the first, up to what a site adds to it
    /// (`rust,no_run`, `js:app.js`, `ts{1,3}`, `python title="a.py"`). Pandoc's way of writing it counts too:
    /// `{.python .numberLines}` names its first class. Nil when there is none.
    static func fenceName(_ tag: String) -> String? {
        var tag = Substring(tag.trimmingCharacters(in: .whitespaces))
        if tag.hasPrefix("{") {
            tag = tag.dropFirst().drop { $0.isWhitespace }
            guard tag.hasPrefix(".") else { return nil }
            tag = tag.dropFirst()
        }
        let word = tag.prefix { !$0.isWhitespace && !"{},:".contains($0) }.lowercased()
        return word.isEmpty ? nil : word
    }

    /// The names a fence gives a language that are neither Sidewatch's own nor a file extension.
    private static let fenceAliases: [String: Language] = [
        "apache": .apacheconf,
        "bazel": .starlark,
        "c#": .csharp,
        "console": .bash, "sh-session": .bash, "shell": .bash, "shell-session": .bash, "shellsession": .bash, "terminal": .bash,
        "containerfile": .dockerfile, "docker": .dockerfile,
        "delphi": .pascal,
        "django": .jinja,
        "dos": .batch,
        "emacs-lisp": .elisp,
        "f#": .fsharp,
        "golang": .go,
        "graphviz": .dot,
        "html5": .html,
        "ipython": .python, "pycon": .python, "python3": .python, "py3": .python,
        "justfile": .just,
        "nginxconf": .nginx,
        "node": .javascript, "nodejs": .javascript,
        "obj-c": .objectivec, "objc": .objectivec, "objective-c": .objectivec,
        "obj-c++": .objectivecpp, "objc++": .objectivecpp, "objective-c++": .objectivecpp, "objective-cpp": .objectivecpp,
        "octave": .matlab,
        "postgres": .plpgsql, "postgresql": .plpgsql,
        "posh": .powershell, "pwsh": .powershell,
        "rails": .ruby,
        "requirements": .piprequirements,
        "vb.net": .vbnet,
        "viml": .vimscript,
        "wasm": .wat,
        "x86asm": .assembly,
    ]
}
