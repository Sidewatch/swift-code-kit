# Audit log

Last full audit: **17 Sep 2026** — every source file covered by the MECHANICAL checks below (build warnings, tests,
dead-code and risk-pattern scans, docs drift); line-by-line logic review was targeted at the areas changed since
5 Sep 2026, not the whole tree. Nothing needs re-scanning unless it changed after that date. Add a dated line under *History* when you audit again, and keep the
*Known non-issues* list current so the next pass skips them.

## What a full audit checks

1. `swift build` warnings (none allowed except those listed under known non-issues) and `swift test` green.
2. Dead code: every `func`/type/property declared once and referenced nowhere in the app or the family
   (`grep -w` across `*.swift` AND non-Swift files — selectors and MCP names live in strings). Protocol
   requirements, `override`s, `@objc` actions and public API are NOT dead because Sidewatch does not call them.
3. Risky patterns: `Timer` without `invalidate`, `addObserver(forName:)` without `removeObserver`, `as!`, `try!`
   outside literal regexes, `fatalError` outside `init?(coder:)`, `print(` outside harnesses, TODO/FIXME left behind.
4. Docs drift: every name in CLAUDE.md's module map exists; AGENTS.md mirrors CLAUDE.md; README Usage matches the API.

## Result on 17 Sep 2026

- Build: clean. Tests: green.
- Fixed: `templateTagRegex`: dropped an unnecessary `nonisolated(unsafe)`.
- Fixed: Queries: revived dead patterns (later catch-alls outranked them) in Go, Python, Rust, PHP; Scala/Kotlin import lines; `@plain` role; `dumpCaptures` 30-char filter — see `65304fc` and the app's CLAUDE.md.

## Logic review — 18 Sep 2026 (every source and test file, line by line)

Fixed, each pinned by a test that fails against the old code:

- **A call was a breadcrumb scope.** `breadcrumbScopes` accepted any node whose type contains a
  definition word and that has a `name` field; Java's `method_invocation` and Lua's `function_call`
  satisfy both, so a caret inside a multi-line call's arguments read the CALLED method as an
  enclosing definition — `["A", "run", "call"]` for `other.call(1,\n 2)` — which grew a breadcrumb
  and pinned the call's line in sticky scroll. Node types containing `call` or `invocation` are
  skipped now (`call_signature` has no name field and was never a scope).
- **`colorFromHex("#+12345")` was a colour.** `UInt64(_:radix:)` accepts a leading sign; every
  character after the `#` must be a hex digit.
- **`url(//cdn…)` in SCSS/Less started a comment.** The stylesheet scanner exempted `//` only after a
  `:`; a protocol-relative unquoted URL follows `(`, and treating it as a comment swallowed the `;`
  that ended the `@import`, so the next rule's prelude began there and the outline listed
  `@import url( .a` (as a module) in place of `.a`.

Reviewed and sound: the grammar table and its lazy compile under a lock, `prunedQuerySource` /
`QuerySourceScanner`, `collectHits`' clip in source coordinates and the precedence windows,
`applyResolved`'s desired-run diff (zero writes on settled text — pinned by the
`didProcessEditingNotification` test), `injectionSites` / `mergeAscending` / `combinedParse`, the
template-tag masking, `HighlightSession` (the mirror kept in step by `noteEdit`, the desync drop, the
generation-stamped warm-up, the O(1) `currentTree` check), `ProjectSymbolIndex` (supersession by
generation, the mid-build replay, the one-batch rescan queue, the sorted-name cursor),
`SymbolQueries` and `visibleLanguages`, `SymbolOwners`, `CodeIndenter` (frozen interiors, the
closer-at-opener rule, the iterative walk), `ReceiverInference`, `EmbeddedMarkupHighlighter`'s region
scan and complement, `SyntaxHighlighter`'s one-pass string/comment merge, `HTTPRequestHighlighter`'s
state machine, `CustomLanguageDefinition`'s rule compile and friendly decode errors,
`CustomLanguageStore`'s per-file fingerprint, `MarkdownOutline` (fences, the 3-space cap, CRLF),
`StylesheetOutline` (banners, `//` banners, variables, the selector limit), `CompletionProvider`
(the empty-provider result deliberately not cached), `LanguageBuiltins` and `cardKind`. The module
map was missing `Rules/`, `Models/`, `Extensions/`, `SymbolKind`, `OutlineNode`, `StylesheetScanner`,
`SymbolOwners`, `SymbolQueries` and `CommentKeywords`; it lists every file now.

## Known non-issues (do not "fix" these again)

- SOML paints a date (`2026-11-01`) as a number, as its instants and durations are; the official TextMate grammar scopes
  instants and durations and leaves a date plain. A date is a scalar of its own type in the specification.
- A capitalised name an AnTT signature declares (`Triple : Type 0`) is a type, where Anthropic's own grammar calls it a
  function; each of several names in one signature (`lo mid hi : Tri`) is declared, where that grammar marks the first.
- Blood runs on a rule table, though it has an official tree-sitter grammar: that is 4.0 MB compiled, and a grammar is not
  added for colour. The grammar is the reference the table was checked against (31 Dec 2026, below).
- Blood's namespaces are plain (`std.sys` in `std.sys.Clock`), a `$name` is a variable in a string and in a `quote`, and the
  names in a pattern's braces (`TooBig { n }`) are plain. The official query colours these otherwise, on purpose or by chance.
- Rattle runs on a rule table, not a tree-sitter grammar. The two community grammars were not evaluated.
- `ResolvingQueryCursor` / `next()` deprecation warnings (3 sites): SwiftTreeSitter asks for `ResolvingQueryMatchSequence`. Deliberately left — the migration touches the hot query loop and wants its own measured change.
- `TreeSitterHighlighter.loadedCount` had no caller — removed 13 Oct 2026.
- `CommentKeywords.regex` is a `try!` on a literal pattern — fine.
- Grammar queries cannot load under `swift test` (Bundle.main); paint is proven by `Sidewatch --dump-captures` / `--probe-highlight-coverage`.
- Luau's long brackets in a scope scan's skip list are written out for levels 0 to 4 (`LuauRules`' `anyLevel`): a scan
  joins its patterns into one, where the backreference form would name another pattern's group. A long string or
  comment of level 5 or more is still painted whole by its own rule.
- Luau's built-in type names (`number`, `string`…) are types only after `:` or `->`, so `string.format` stays the
  library; inside a function type's brackets they stay plain, where Pygments and Shiki disagree and check nothing.
- Godot Resource keeps two accepted oracle entries (`scripts/highlight-oracle/accepted/gdresource.json` in the app):
  Shiki 3.23.0's grammar scopes a `type="…"` value and any `"res://…"` as code; Godot's variant parser reads both as
  strings.

## History

- 17 Sep 2026 — full audit (app + all 20 libraries), Claude with David.
- 18 Sep 2026 — logic review (every source and test file, line by line), Claude with David.
- 22 Sep 2026 — `Structure/YAMLStructure` added (the grammar already vendored for highlighting, read as ordered values); `YAMLStructureTests`.
- 22 Sep 2026 (later) — Markdown inline injection: chunks parsed one at a time (`separatelyParsed`), never combined — combined, two list items' code spans read as one and whole documents went string-coloured; pinned by `testMarkdownInlineChunksAreParsedSeparately`. `HighlightSession.fullParseCount` / `incrementalParseCount` are public for the app's `--dump-highlight --live`.
- 25 Sep 2026 — 20 rule tables for the languages a corpus sweep found flat or nearly so; `RuleTableCoverageTests` (three roles per table; the mutant that drops a mapping fails); the rule-table snapshot re-recorded.
- 25 Sep 2026 — nine more rule tables (BibTeX, DOT, EdgeQL, go.mod, MANIFEST.MF, Meson, Quarto/R Markdown, .strings, Texinfo); `YAMLStructure.site(in:path:)` (`YAMLEditSiteTests`; mutants: the pair's whole range and a reversed sequence each fail).
- 3 Oct 2026 — local grammar patches for bash 5.3 / escaped test operators, Dockerfile multi-name `ARG` and valueless flags, and the Swift typed-throws keyword (`Grammars/VERSIONS.md`), plus `defer` as a keyword in the Swift query; Quarto and R Markdown chunks painted in their own languages through `EmbeddedMarkupHighlighter` (one parse per language across all chunks, one table pass per language), front matter as YAML. `ShellDockerSwiftGrammarTests` (mutant: the unpatched grammars and query, 6 of 7 fail; the seventh is the `deferred` guard), `ExecutableMarkdownTests` (mutant: no chunk language, 4 of 7 fail; the other three pin fences, options and text blocks, which that mutant leaves alone).
- 9 Oct 2026 — corrupt-input pass (`DeepStructureTests`). Fixed: every structure reader converted a
  grammar's tree by one call per nesting level, so `a: [[[[…` 50,000 deep overflowed the main thread's
  stack in `YAMLStructure.convert` (the app crashed, signal 11, `KERN_PROTECTION_FAILURE` in the stack
  guard). `StructureDepth.limit` (256) now bounds `YAMLStructure.convert`, `TOMLStructure.build`,
  `XMLStructure.build` and `PlistStructure.build`; a value past it reads as `StructureDepth.exceeded`.
  Measured and fixed differently for XML: tree-sitter-xml's parse goes quadratic and error-ridden past
  about a thousand nested elements (0.08 s at 1,000, 2.0 s at 8,000, 167 s and a nil result at 50,000),
  so `XMLStructure.located` and `PlistStructure.located` refuse the depth BEFORE the parse with
  `StructureDepth.exceedsLimit(markup:)` — one linear pass counting tags, CDATA and comments skipped,
  leaving at the limit — and answer a one-row document that says so (4 ms at 50,000). Mutants: YAML and TOML
  unguarded each crash the test process (signal 11); XML unguarded returns nil after 167 s.
- 27 Oct 2026 — Luau and Godot Resource: rule tables (`LuauRules`, `GDResourceRules`) and regex outlines written from
  the official rules (luau.org's grammar and lexer and the Luau RFCs; Godot's TSCN format page and its variant
  parser), and checked by the app's oracle against Pygments 2.21.0 and Shiki 3.23.0: Luau has no differences, Godot
  two reasoned ones (above). `LuauRulesTests`, `GDResourceRulesTests` and the detection tests; 40 mutants, one per
  rule, all caught. Fixed on the way: `RuleScope` compiled its scan without `.anchorsMatchLines`, so a rule's own
  `.*$` comment passed as something to step over (Haxe's and SAS's `//`, Nix's `#`) matched only on a text's last
  line, and Stata's `^` comment line only on its first. An apostrophe in a Haxe `//` comment, or a quote in a Nix `#`
  comment, inverted every interpolated string after it (its text painted as code, the code between as string). The
  scan now reads `^` and `$` as every rule does (`RuleScopeTests`; the old options fail both); the whole corpus is
  unchanged (0 unexplained, 0 stale). New tests read paint through the shared `Tests/.../Support/PaintedKinds`; the
  older test files keep their own marker palettes.
- 29 Oct 2026 — two main-thread stalls found by Sidewatch's stall meter, fixed. (1) Every `HighlightSession` pass over a
  top-level HTML document ran the template-tag regex (`templateTagRanges`) over the whole text, read through the text
  storage a character at a time: 5.3–5.5 s a minimap slice on a 16 MB page (the same regex over a contiguous copy
  takes 135 ms). The session finds the tags once per edit (`TemplateTagMemo`, keyed by its generation) in its own
  UTF-16 mirror, and a range with no `<#` or `{{` is never searched (`mayHoldTemplateTag`); other callers search as
  before. (2) An injected language's grammar compiled on the main thread when a pass met it before the launch warm-up
  had (375 ms for Swift): `collectInjectionHits(awaitsGrammars:)` leaves it in the host's colours and
  `requestGrammar(_:)` compiles it in the background, once, announcing it through `onRequestedGrammarReady`. Opt-in:
  the session awaits; one-shot callers (Quick Look, snippets, dumps) still compile in place, since nothing would paint
  them again. Markdown's inline grammar now compiles with its block grammar. Tests: `TemplateTagMemoTests` (4),
  `HighlightSessionInjectionTests` (3: the session colours exactly as the searching highlighter, searched once per
  edit; a tag-free page never searched; an uncompiled injection compiled in the background and coloured when it
  lands), `GrammarWarmUpTests` (a request answers at once, compiles once, lands once); the shared
  `Tests/.../Support/SourceGrammars` builds HTML and JavaScript from the source tree. Mutants, each run and restored:
  the session compiling injections in the pass, the session asking no memo, the memo never forgetting a version,
  every range searched, the injection lookup ignoring `awaiting`, requests not deduplicated — all caught. A test seam,
  `mainThreadGrammarWaitsForTesting`, counts the main thread asking for a grammar not compiled yet (a compile or a wait
  on the thread that must never wait); a host's harness holds its promise to it (Sidewatch's first-use check), and its
  own test catches the count not being kept. 866 tests.
- 13 Nov 2026 — review. Fixed: `YAMLStructure.keyName` converted a key from depth 0, so mappings nested as KEYS escaped `StructureDepth.limit` (a stack overflow; `testMappingsNestedAsKeysCountAgainstTheSameLimit` crashes on the code before). `MarkupOutline` copied the open-element stack for every tag and `SymbolOwners.owners` asked every symbol for each member's owner; both ask less, behaviour unchanged, not timed. Left open, each wanting a measurement: injections transcode the whole host document per pass (`combinedParse`), `EmbeddedMarkupHighlighter.highlight` is O(document) per call, `SyntaxHighlighter.fixedText` copies the document for a paint of 16,384 characters, `noteEdit` scans from offset 0; and two correctness items: `CodeIndenter` numbers lines two ways (a lone CR or U+2028), an empty string or comment match switches its rule off for the paint.
- 2 Dec 2026 — ignore files by git's own pattern rules (`man gitignore`, PATTERN FORMAT, git 2.56). Fixed: a `#`
  anywhere opened a comment, so `foo#bar` and the escaped `\#name` painted as comments; a comment is now a line whose
  first glyph is `#` (`exactLineComment`). Added: the anchoring leading `/` and folder-only trailing `/` beside `!`,
  POSIX classes inside a range (`[[:digit:]]`), backslash escapes as literals. `GitignoreRulesTests` (5 tests); mutants
  caught: a comment anywhere, no trailing slash, no anchoring slash, no escapes, no POSIX classes, no negation, no
  `.distignore`. No reference highlighter covers ignore files, so `highlight-accuracy` cannot check them.
- 10 Dec 2026 — a stylesheet's selector names. Plain CSS painted `.card`, `#main` and every property name in one
  role (upstream's query captures all three `@property`), so a stylesheet was one colour in every theme; the SCSS/Less
  rule table, and the CSS one a preview's code block uses, already gave selector names the function colour. The CSS
  query now does too (`(class_name) @function`, `(id_name) @function`); a pseudo-class and an attribute selector keep
  the property colour, a type selector the keyword colour, property names and custom properties the property colour.
  `OraclePassR3Tests.testStylesheetSelectorNamesStandApartFromPropertyNames` (both tiers). Mutants, each run and
  restored: a class left `@property`, an id left `@property`, the selector pattern moved last (it took `:hover`) —
  all caught. 886 tests. Left as it was: the rule tables paint property names in the type colour, the query in the
  property colour.
- 11 Dec 2026 — `ExcerptSource` and `ExcerptLineIndex`: a file kept for many excerpts. `highlightedLines` found the file's lines and copied its whole text into a storage on every call, so each excerpt of a 1.9 MB file cost about 1.4 billion instructions on the main thread (measured through the app's Find in Files preview); a source finds the lines once, off the main thread, copies the text at the first excerpt and then pays the query over the lines asked for. `ExcerptSourceTests` (8): its lines are the session's own, colour for colour; one copy and one parse however many excerpts; a session whose parse has not landed is never parsed on the main thread (the fallback colours until then); the fallback reads a bounded context; new attributes start the copy again; the index counts and measures lines as `enumerateLines` does (CRLF, lone CR, U+2028, no final terminator, empty). 12 deliberate breaks: 11 fail an assertion, and lines not clamped to the file crash the test run (an index past the end). The stateless excerpt call now shares its body with the source's fallback path (`highlightedLines(of:spans:in:attributes:contextLimit:)`, internal); `ExcerptHighlightingTests` unchanged and passing. Later the same day, `ExcerptSource.plainLines(_:)`: the same lines uncoloured, from the one copy of the text, asking nothing of the session or the fallback, for a host that draws a large file before its parse has landed and colours the rows when it does (the app's Find in Files preview waited 577 ms for a 1.9 MB file's parse before showing its hit; drawn plain first it shows in about 100 ms). Three more tests (11 in all): nothing is asked of either highlighter and nothing is parsed; plain lines stay plain once the same lines have been coloured, and share the one copy; lines the file does not have are left out. 4 deliberate breaks: returning the coloured lines, dropping the base attributes and reading the next line's span each fail an assertion; a range not clamped to the file crashes the test run (an index past the end).

- 20 Dec 2026 — `HighlightedHTML.renderFence(_:tag:)` and `renderSnippet(_:language:)`: PHP with no `<?php` is coloured (the grammar reads it as text), and a `console` or `pycon` session colours only what follows a prompt. The editor's embedded languages read the same fence names. Known gap: PHP without `<?php` inside a Markdown file's SOURCE is still plain in the editor. Mutant killed: a session's output coloured.
- 22 Dec 2026 — SOML, Rattle and AnTT: rule tables (`SOMLRules`, `RattleRules`, `AnTTRules`) and outlines (`SOMLOutline`;
  regex tables for the other two), written from SOML's specification v0.1 and from anthropics/rattle at 3237c14. The
  braces of a Rattle contract, a ghost form and `prove!` are painted by AnTT's rules. Checked against:
  - SOML's conformance suite: the outline's keys equal the expected keys in every valid case but one (two keys that
    differ only in Unicode normalisation, which Foundation's dictionary merges in the expected value). It is a test:
    `SOML_CONFORMANCE=<copy of conformance/> swift test --filter SOMLOutline`; skipped without the variable.
  - SOML's official TextMate grammar over the suite's 1,365 files: no difference but dates (above). It found a real
    fault, a quoted key holding `#` or `/*` read as a comment, fixed by one scan for keys, values and comments.
  - Anthropic's AnTT grammar over the repository's 43 `.antt` files: 99.92% of characters the same, the rest above; and
    the samples of its word list (`AnTTRulesTests`).
  - A community TextMate grammar for Rattle over 166 real `.rt` files: 98.2% the same. The largest groups of the rest
    were read and are conventions of this library (constants, attributes and lifetimes in their own colours).
  Time at 300 KB: SOML 0.044 s, AnTT 0.062 s, Rattle 0.120 s (Rust 0.211 s). Unfinished and hostile input (unclosed and
  20,000-deep braces, lines of 300,000 characters): one hang found and fixed, AnTT's `from` reading to the line's end
  (now 0.45 s, `testALongLineOfImportsPaintsAtOnce`). 75 mutants, one per rule: 71 caught, the other four paint the same
  (the plain-identifier rule twice; AnTT's numerals and bytes inside a contract, which Rust's rules already paint).
- 31 Dec 2026 — Blood: `BloodRules` and a regex outline, from the word lists of its official grammar and its language
  reference (v0.0.28, anomalyco/blood at 5399058). Most of its keywords are keywords only where their construct starts.
  A regex outline can now say its declarations may have no body (`bodiless`), so `type Port = u16` does not take the
  braces of the declaration after it. Checked against:
  - The official tree-sitter grammar, built and painted through this library, over 155 real files (2.4 million
    characters): 98.8% the same. The largest groups of the rest are the choices listed above. In a `"""` string the table
    does more: the grammar reads one as a single token, so the holes in it stay string-coloured there.
  - It found three faults, each now a test: the `b"` that ends `"a${x}b"` read as the start of a byte string, which
    coloured the code after it as text; a `}` in a string's own text hiding where its last hole ends; contract words
    (`needs`, `fails`) coloured where they are names.
  Time at 300 KB, on a busy Mac: the showcase 0.50 s and real code 0.24 s, down from 1.78 s for the first version (Kotlin
  1.00 s, Rust 0.59 s, CUE 0.19 s in the same run). Unfinished and hostile input, 28 files of up to 260 KB: two that never
  finished, an unclosed `r#"` repeated and a long dotted chain, both fixed (`testUnclosedTextIsPaintedOnce`). 11 mutants,
  all caught.
- **28 Dec 2026, hostile nesting.** Two faults, found by the app's corrupt-input run and reproduced here before the fix:
  - 255 or more nested Markdown blocks ended the process (the scanner wrote past tree-sitter's state buffer). Fixed in the
    vendored scanner (`Grammars/VERSIONS.md`); seven openers at 253, 254, 255 and 2,000 deep, and eight kinds of block
    inside 254 quotes, are tests. The other vendored scanners' save functions were read: each is of a fixed size or
    checks its room.
  - 100,000 unclosed brackets held a highlight pass for 23 to 32 s: a query looks along each token's later siblings for a
    named one, and an error node of brackets has none. `MutableTree.isRunaway` finds such a tree and it is not queried,
    so its text stays uncoloured. 0.4 s in a debug build. A broken file of a usual size is coloured as before (tests).
  - Limit: the search for an error node stops after 20,000 nodes, so one that follows more siblings than that is not found.
  - 12 mutants, all caught. Full suite 945 tests, passed.
