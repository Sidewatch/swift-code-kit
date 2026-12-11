# Swift Code Highlighting

Syntax highlighting for macOS `NSTextStorage`, with two backends behind one `CodeHighlighter` protocol: a tree-sitter engine driving 28 grammars, all vendored as local SwiftPM C targets under `Grammars/` (Bash, C, C++, C#, CSS, Dart, Dockerfile, Go, HTML, Java, JavaScript, JSON, Kotlin, Lua, Markdown — upstream's dual block + inline parsers, PHP, Python, Ruby, Rust, Scala, SQL, Swift, TOML, TSX, TypeScript, XML, YAML), queries shipped as `.bundle` resources (TSX shares the TypeScript bundle) — and a dependency-light regex fallback so **every** language [`CodeLanguage`](CodeLanguage.md) recognizes gets sensible coloring. Beyond coloring, the tree-sitter side powers symbol outlines, a project-wide definition index, hover docs, breadcrumbs, and structural selection. Depends on [SwiftTreeSitter](https://github.com/ChimeHQ/SwiftTreeSitter) and `CodeLanguage`; AppKit-only (`NSColor`/`NSTextStorage`).

## Features

- **Tree-sitter highlighting** — `TreeSitterHighlighter` parses the whole buffer and applies each grammar's `highlights.scm` (later-pattern-wins precedence, `#eq?`/`#match?` predicates resolved), with recursive injection highlighting for embedded languages (CSS/JS in HTML, HTML in PHP, …)
- **Incremental sessions** — `HighlightSession` keeps the parsed tree alive between highlight passes: the document parses **once**, viewport re-highlights while scrolling run the query against the cached tree (no re-parse), and `noteEdit(range:replacementLength:newText:)` re-parses **incrementally** via tree-sitter's `tree.edit`; `invalidate()` forces one fresh parse after a reload (injected sub-languages still re-parse per pass; an injected language not compiled yet compiles in the background, never in a pass)
- **Regex fallback** — `SyntaxHighlighter` colors an `NSTextStorage` in place with per-language rule tables plus family-level rules (c-like, ruby-like, lisp-like, ml-like, shell, markup, config, sql, tex, data) for everything else; strings and comments are resolved in one left-to-right scan so neither can repaint the other
- **Custom languages** — `CustomLanguageDefinition` decodes a hand-written JSON file describing a niche language (comment markers, string delimiters, keyword lists, raw-regex patterns) and `SyntaxHighlighter(custom:colors:)` compiles it into the same rule tables the built-in languages use — see [Custom languages](#custom-languages)
- **Symbol extraction** — `TreeSitterHighlighter.symbols(in:language:)` returns every definition (`Symbol`: name, `SymbolKind`, range, line) via the hand-written `SymbolQueries`, for outlines and Go-to-Symbol
- **An outline for every language** — `DocumentOutline` picks the source per language: Markdown-family headings, stylesheet sections, the tree-sitter definitions, a data file's keys to three levels (JSON, YAML, TOML, XML, property lists), a page's or template's structure and code (`MarkupOutline`: HTML, Vue, Svelte, Astro, Razor, ERB, EJS, JSP — headings by level, `#id`s, landmarks, top components, and the outline of each `<script>`, `<style>`, frontmatter, `@code` block and `<%! %>` declaration), Nix bindings two levels deep, reStructuredText section titles, or `RegexOutline`'s declaration patterns for the 141 languages without a grammar (Raku, Elixir, Perl, R, Julia, Haskell, Zig, LaTeX sections, INI sections, diff files and hunks…), nested by indentation, braces or level
- **Project-wide index** — `ProjectSymbolIndex` builds a name → `DefLocation` map over a whole tree on a background queue (skips the settable `ProjectSymbolIndex.skipDirs` — `.git`/`node_modules`/… by default; 500 KB and 5000-file caps), with incremental `updateFile(_:)` and superseding rebuilds, for cross-file Go-to-Definition — plus `definitions(matchingPrefix:limit:)`, a bounded case-insensitive prefix query (binary search over a lazily-rebuilt sorted name mirror) cheap enough to call per keystroke from a completion popup
- **Completion** — `CompletionProvider` ranks candidates across four prefix-matched tiers (current-file symbols, project symbols, language built-ins, buffer words); `LanguageBuiltins.completions(for:)` adds a language's standard functions/methods/globals (PHP `array_*`, JS `map`/`filter`, Python `enumerate`…) from small names-only text resources, lazily loaded per language — so common stdlib completes without a language server
- **Hover docs + breadcrumbs** — `hoverInfo(for:in:language:)` returns a highlighted signature plus the doc comment above it (markers derived from the language's own comment tokens); `breadcrumbs(at:text:language:)` returns the enclosing definition path
- **Structural selection** — `enclosingNodeRange(selection:text:language:)` (Expand Selection) and `siblingRange(of:text:language:forward:)` walk the syntax tree
- **Theme-agnostic** — you supply colors via `TokenColorProviding`; the process-wide `HighlightTheme.colors` feeds the tree-sitter engine, and colors are read live so a theme change just needs a re-highlight
- **Color-chip switch** — `showColorChips`, the host's preference for marking colour literals (finding them is swift-text-ops' `CSSColorScanner`)
- **Headless validation** — `dumpCaptures(path:)` prints every token → capture → role for a file, so highlighting can be verified without a GUI
- **Tested** — unit tests cover the regex backend, capture-role mapping, hit precedence/clipping, doc-comment extraction, symbol queries (compiled against the real grammars), and the index's path canonicalization

### YAML as structure

```swift
// The vendored tree-sitter-yaml grammar read as ordered structure, for a tree preview:
// mappings in file order, scalars typed, quotes and block scalars resolved.
YAMLStructure.value(of: "version: \"3.9\"\nports: [80, 443]\n")
// .mapping([Pair("version", .string("3.9")), Pair("ports", .sequence([.integer(80), .integer(443)]))])
```

## Requirements

- macOS 14+
- Swift 6.2+ (Swift 6 language mode)

## Installation

### Swift Package Manager

```swift
dependencies: [
    .package(url: "https://github.com/Sidewatch/swift-code-kit.git", from: "0.1.0")
]
```

> **Dependencies:** CodeLanguage (the language table) and swift-data-converter (the `StructuredValue` model the structure readers produce). Both are path siblings in the Sidewatch family.

> **Bundles note:** the grammar query files are SwiftPM resource bundles — the host app must ship the built `.bundle`s next to its executable (Sidewatch's `bundle.sh` does this) or `TreeSitterHighlighter` loads no grammars and `supports(_:)` is false for everything; fall back to `SyntaxHighlighter`.

## Usage

```swift
import CodeHighlighting
import CodeLanguage

// Your theme: a color per token role.
struct MyColors: TokenColorProviding {
    func color(for kind: TokenKind) -> NSColor {
        switch kind {
        case .comment:   return .systemGreen
        case .string:    return .systemRed
        case .keyword:   return .systemPurple
        case .type:      return .systemTeal
        case .number:    return .systemOrange
        case .function:  return .systemBlue
        case .attribute: return .systemTeal
        case .variable:  return .labelColor
        case .property:  return .systemIndigo
        }
    }
    var foreground: NSColor { .textColor }
}

// The tree-sitter engine reads the process-wide provider; set it once at launch.
HighlightTheme.colors = MyColors()

// Prefer tree-sitter when a grammar is bundled; fall back to regex.
let language = CodeLanguage.Language.detect(for: fileURL)
let highlighter: CodeHighlighter = TreeSitterHighlighter(language: language)
    ?? SyntaxHighlighter(language: language, colors: MyColors())
highlighter.highlight(textView.textStorage!, in: editedRange)   // main thread

// Or let one shared cache choose the tier and build each highlighter once. It never waits on a
// grammar compile: the regex tier stands in until the grammar is ready, then it calls back.
let cache = HighlighterCache(colors: MyColors())                 // main actor
cache.onGrammarReady = { language in /* re-highlight editors showing `language` */ }
cache.highlighter(for: language).highlight(textView.textStorage!, in: editedRange)
cache.clear()   // after a theme change: the next request builds against the new colours
```

### Incremental highlighting for large files

`TreeSitterHighlighter.highlight` re-parses the whole buffer every call. For big documents that are re-highlighted per viewport while scrolling, hold a `HighlightSession` per open file instead — it parses once and then only runs the query:

```swift
// One session per (document, language); nil when no grammar is bundled.
let session = HighlightSession(language: language)

// First call parses the document once; every later call reuses the tree.
session?.highlight(in: storage, text: storage.string, clip: viewportRange)   // main thread

// After each storage mutation, describe the edit (old-text coordinates) and
// hand over the full new text — tree-sitter re-parses only what changed.
session?.noteEdit(range: replacedRange, replacementLength: insertedLength, newText: storage.string)

// On reload / external change / language switch: drop the tree.
session?.invalidate()

// A session never compiles a grammar in a pass: an injected language (a Markdown fence, an HTML <script>) whose
// grammar is not compiled yet stays in the host's colours, compiles in the background, and this says when to paint
// again. The same request serves any highlight that must not wait (a rendered page's fenced block).
TreeSitterHighlighter.onRequestedGrammarReady = { language in /* re-highlight what may hold `language` */ }
if !TreeSitterHighlighter.requestGrammar(.swift) { /* show it plain for now */ }
```

### Excerpts: a few lines of a file, coloured as they read in it

A slice of a file highlighted on its own loses what came before it: tree-sitter-php reads a slice without the file's
`<?php` as inline HTML and colours nothing, and a slice that starts inside a block comment or a `<script>` reads wrongly
in any language. For a search hit and the lines around it, ask for the lines and pass the whole file:

```swift
// Lines are 0-based closed ranges, ascending; each comes back as its lines, terminators dropped.
let plain: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: colors.foreground]

// Stateless, any tier: one parse for all the ranges, reading at most `contextLimit` UTF-16 units before a range
// (256 KB by default); ranges far apart are parsed apart, so a parse never reads more than twice that plus its range.
let lines = cache.highlighter(for: language).highlightedLines(of: text, in: [289...309], attributes: plain)

// Stepping through one file's excerpts: parse it once, off the main thread, then each call is only the query.
// `session(for:)` never waits on a compile: nil while the grammar compiles (or where there is none).
if let session = cache.session(for: language) {
    session.warmUp(text: text) {                                  // parses in the background; called on main
        let lines = session.highlightedLines(of: text, in: [289...309], attributes: plain)
    }
}
```

`highlight(_:inRanges:)` (every `CodeHighlighter`) colours several ranges of one storage; tree-sitter parses once for all
of them.

Both calls above find the file's lines and, from a session, copy the whole text into a storage every time: a cost per
excerpt that grows with the file (about 1.4 billion instructions an excerpt at 1.9 MB, measured through the app's
preview). For many excerpts of one file, such as a pane that shows a hit and then draws more of the file around it,
keep an `ExcerptSource`:

```swift
let index = ExcerptLineIndex(text: text)              // every line's range, one pass; any thread
let source = ExcerptSource(
    text: text, index: index, session: cache.session(for: language),
    fallback: cache.highlighter(for: language), attributes: plain)
session.warmUp(text: text) {                          // as above: the source never parses on the main thread
    let rows = source.lines(289...309)                // the text is copied at the first call, never again
    let more = source.lines(310...709)                // costs the query over these lines only
}
source.restart(attributes: other)                     // another font or theme: lines asked for next are coloured afresh
```

While the session has no tree (its parse has not landed, or the language has no grammar and `session` is nil) the
lines come from `fallback` with its bounded parse, and `readsFromTree` says which. The lines of a source are the
session's own, colour for colour (`ExcerptSourceTests`).

A host that will not wait for a large file's parse shows `source.plainLines(289...309)` meanwhile: the same lines in
the base attributes, asking nothing of the session or the fallback, from the one copy of the text. When the parse
lands, `lines(_:)` gives them coloured, and the host lays their `.foregroundColor` over the rows it drew.

An HTML document's template tags (`<# #>`, `{{ }}`, WordPress's `wp.template`) are found once per edit, in the session's
own copy of the text, and a document with no `<#` or `{{` is never searched: every pass used to search the whole text
through its storage (5.5 s a pass at 16 MB).

### Outlines

```swift
// The outline of an open document: tree-backed sources read the session's cached tree.
let symbols = DocumentOutline.symbols(in: text, language: .raku, session: session)
let roots = OutlineTree.build(from: symbols)  // nested by scope

// A file that is not open (parses the tree-backed sources itself; not for the main thread on big files).
let keys = DocumentOutline.symbols(parsing: json, language: .json)
```

### Symbols, hover docs, breadcrumbs

```swift
// Every definition in a file (for an outline / Go-to-Symbol).
let symbols = TreeSitterHighlighter.symbols(in: text, language: .python)
for s in symbols { print(s.kind.label, s.name, "line", s.line) }

// Signature + doc comment for a hovered word.
if let hover = TreeSitterHighlighter.hoverInfo(for: word, in: text, language: .go) {
    print(hover.kind, hover.signature.string, hover.doc)
}

// Enclosing definition names at a cursor offset, outermost → innermost.
let path = TreeSitterHighlighter.breadcrumbs(at: offset, text: text, language: .typescript)
// e.g. ["UserRepository", "findById"]
```

### Project-wide Go-to-Definition

```swift
let index = ProjectSymbolIndex()
index.build(root: projectURL) {          // background build; completion on main
    let defs = index.definitions(of: "parseConfig")   // [DefLocation]
}
index.updateFile(changedURL)              // incremental: re-index or drop one file
index.invalidate()                        // e.g. on project switch
```

### Prefix query (completion)

```swift
// Case-insensitive, one DefLocation per matching name, alphabetical, capped.
// Binary search + a walk of the run — no scan of the project's symbols, so
// this is safe on a typing path. Read on the main queue.
for def in index.definitions(matchingPrefix: "getUs", limit: 50) {
    print(def.name, def.kind.label, def.url.lastPathComponent)   // getUserById function User.swift
}
```

### Structural selection

```swift
// Expand Selection: smallest node strictly larger than the current selection.
let bigger = TreeSitterHighlighter.enclosingNodeRange(selection: sel, text: text, language: .rust)

// Jump to the next named sibling.
let next = TreeSitterHighlighter.siblingRange(of: sel, text: text, language: .rust, forward: true)
```

## Custom languages

For languages neither backend knows (in-house DSLs, niche formats), users can supply a JSON definition and get regex highlighting through the exact same engine — `SyntaxHighlighter(custom:colors:)` compiles it into the same rule tables the built-in languages use, including the string/comment precedence merge. File discovery (where the JSON lives, matching it to files by `extensions`/`filenames`) is the host app's job; the package provides the model and the highlighter.

```swift
let data = try Data(contentsOf: definitionURL)
switch CustomLanguageDefinition.decode(from: data) {   // errors are written for the JSON's author
case .success(let definition):
    let highlighter = SyntaxHighlighter(custom: definition, colors: MyColors())
    highlighter.highlight(storage, in: fullRange)
case .failure(let error):
    print(error.localizedDescription)   // e.g. `patterns[3] has unknown kind "keyowrd". Valid kinds: …`
}
```

### The JSON format

Only `name` and `extensions` are required. Everything else is optional; `numbers` and `functionCalls` default to `true`. A complete reference definition — JSFX, REAPER's EEL2 effect DSL:

```json
{
  "name": "JSFX",
  "extensions": ["jsfx"],
  "lineComment": "//",
  "blockCommentStart": "/*",
  "blockCommentEnd": "*/",
  "stringDelimiters": ["\""],
  "caseInsensitive": true,
  "keywords": ["function", "local", "instance", "static", "global", "globals", "loop", "while"],
  "constants": ["srate", "samplesblock", "num_ch", "tempo", "play_state", "play_position", "beat_position", "ts_num", "ts_denom", "trigger", "pdc_delay", "pdc_bot_ch", "pdc_top_ch", "ext_noinit", "ext_nodenorm", "ext_tail_size", "gfx_w", "gfx_h", "mouse_x", "mouse_y"],
  "numbers": true,
  "functionCalls": true,
  "patterns": [
    { "pattern": "\\bspl(?:[0-9]|[1-5][0-9]|6[0-3])\\b", "kind": "variable" },
    { "pattern": "\\bslider\\d+\\b", "kind": "variable" },
    { "pattern": "^(?:desc|in_pin|out_pin|filename|import|options|tags|slider\\d+):", "kind": "keyword" },
    { "pattern": "^@(?:init|slider|block|sample|serialize|gfx)\\b", "kind": "attribute" },
    { "pattern": "\\$x[0-9a-fA-F]+", "kind": "number" },
    { "pattern": "\\$'(?:\\\\.|[^'])'", "kind": "number" },
    { "pattern": "\\$(?:pi|e|phi)\\b", "kind": "number" }
  ]
}
```

Field reference:

| Field | Type | Meaning |
| --- | --- | --- |
| `name` | string, **required** | Display name of the language. |
| `extensions` | [string], **required** | File extensions, without dots. |
| `filenames` | [string] | Exact filenames to claim (for extension-less files). |
| `lineComment` | string | Line-comment marker (literal text, not a regex). |
| `blockCommentStart` / `blockCommentEnd` | string | Block-comment delimiters (both must be set). |
| `stringDelimiters` | [string] | Each delimiter builds the standard escaped-string regex (`\"` and `\\` are skipped inside the literal). |
| `keywords` / `types` / `constants` | [string] | Word lists, joined into `\b`-anchored alternations; each word is regex-escaped. Constants paint with the number-literal color. |
| `numbers` | bool, default `true` | Standard number regex (decimal + `0x…` hex). |
| `functionCalls` | bool, default `true` | Identifier directly before a `(` → function. |
| `patterns` | [{`pattern`, `kind`}] | Raw ICU regexes for anything the fields above can't express. `kind` ∈ `comment`, `string`, `keyword`, `type`, `number`, `function`, `attribute`, `property`, `variable`, `constant`. |
| `caseInsensitive` | bool, default `false` | All built regexes match case-insensitively. |

Rule precedence mirrors the built-in tables: `patterns` apply first (later array entries repaint earlier ones where they overlap), then `keywords`/`types`/`constants`, then numbers and function calls. Comments and strings — from the structured fields *or* from `comment`/`string`-kind patterns — always win over code rules and are resolved together left-to-right, so a `//` inside a string literal can't repaint the line and vice versa.

Two failure modes, by design: a pattern whose **regex** doesn't compile is *skipped* (one bad rule can't take down the definition), while an unknown **kind** string *fails the decode* with a message naming the pattern index and listing the valid kinds — the JSON is hand-authored, so typos fail loudly.

## For agents

Read `CONTRIBUTING.md` first: the folder layout and the PR rules. `swift test` is the whole
check, and a new test must fail before the change it covers. `CLAUDE.md` / `AGENTS.md` carry a
module map.

## License

MIT

**Every language paints.** Languages without a grammar each have a rule table (`Rules/Languages/`), including Erlang, Prolog, Fortran, COBOL, assembly, LLVM IR, Smalltalk, VBScript, XQuery, ABAP, Mermaid, PlantUML, log files, AsciiDoc, reStructuredText, Textile, .gitattributes, JSON5/Hjson, Nix, Pug/Haml/Slim and Jinja. `RuleTableCoverageTests` pins at least three roles per table on a snippet.

**The same thing wears the same role in every tier.** An annotation, attribute or decorator (`@Override`, `#[derive]`, `[Serializable]`, `@MainActor`, a Python or TypeScript decorator) is `.attribute` whether a grammar or a rule table paints it; a markup attribute name (`class=` in HTML, JSX, a template) is `.property`. An interpolated string paints in pieces, so the code in its holes (`${…}`, `#{…}`, `\(…)`, `{…}`) keeps its own colours: tree-sitter queries mark such ranges `@code`, and rule tables build the string with `RuleTables+InterpolatedStrings`. Every language's showcase is checked character by character against Pygments and Shiki (VS Code's TextMate grammars); the differences that remain are listed with reasons beside that check.

`TOMLStructure`, `XMLStructure` and `PlistStructure` read a TOML document, an XML document and an XML property list the same way — off the vendored grammars, as swift-data-converter's `StructuredValue`, mappings in file order — and each answers `site(in:path:)` for the member at a path (a TOML table header's last segment, an XML attribute's name and quoted value or a text element's trimmed content, a plist `<key>` and its element's content; a boolean's site is its whole `<true/>`). Every reader is built on one `LocatedValue` walk that carries the ranges, so the tree and the edit sites are read from the same nodes.

`YAMLStructure.stream(of:)` is the whole file as one value (several documents as a sequence of them, so none goes missing from a tree), and `keyName(_:ns:)` names a key the one way the reader, its edits and the outline all use (`? [a, b]` as its source on one line). `YAMLStructure.site(in:path:)` walks the same tree-sitter nodes as `stream(of:)` (in a file of several documents the first step picks the document) and answers the UTF-16 ranges of the member at a path — its scalar (quotes or the `|` block included) and, in a mapping, its key — so a cell edited in a YAML tree can replace one token and nothing else; what to write there is swift-data-converter's `YAMLEdit`.

## Structure depth

Every structure reader (`YAMLStructure`, `TOMLStructure`, `XMLStructure`, `PlistStructure`) follows a document's nesting to `StructureDepth.limit` (256) levels and reads anything deeper as `StructureDepth.exceeded`, so a line of 50,000 `[` cannot exhaust the stack. XML and property lists are also checked before the parse: `StructureDepth.exceedsLimit(markup:)` counts tags in one pass (CDATA and comments skipped) and a document past the limit is answered as a one-row mapping saying so, because tree-sitter-xml's parse goes quadratic past about a thousand nested elements.
