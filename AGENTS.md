# Swift Code Kit

Source code, understood: which language a file is, and syntax highlighting for it — tree-sitter for 26 grammars, rule tables for the rest.

- Modules `CodeLanguage`, `CodeHighlighting`, each in `Sources/<Module>` with tests in `Tests/<Module>Tests`; `swift test` is the whole check.
- Swift 6 language mode, tools 6.2, macOS 14+.
- Part of the Sidewatch package family; every package follows the same layout and PR rules.
- Each module's user-facing documentation is `Docs/Modules/<Module>.md`; its last audit is `Docs/Audits/<Module>.md` — read it before auditing, and extend it rather than redo it.

## CodeLanguage — `Sources/CodeLanguage`

### Module map
- `Enums/` — enums with no behaviour beyond their cases and labels: HighlightFamily, Language, FileKind (the non-code kinds: image, audio, video, font, archive, database, PDF, 3D model)
- `Extensions/` — extensions on Foundation / stdlib / other types: FileKind+Extensions (each kind's ONE list of extensions, read by Sidewatch's preview routing, its gallery and the file glyphs, and its glyph), Language+FileSymbol (a file's glyph: a FileKind's, else its language's), Language+Detection (game engines' files too: Unity's serialised assets as YAML, Unreal and Unity JSON, Tiled/Roblox/UXML/XLIFF XML, Unity style sheets as CSS, Unreal and Unity shaders as HLSL, Godot shaders as GLSL, Godot's text scenes, resources and project files as Godot Resource, Luau as its own language beside Lua), Language+Metadata, Language+Names (`names(for:)`: every extension and exact filename the detector answers a language from, for a caller that needs to enumerate them — a corpus check asking "is there a fixture for every name we claim?"), Language+FenceTag (`init?(fenceTag:)`: a Markdown fence's first word as a language name, then as an extension; plain text is nil)
- `Models/` — value types — the shape of a thing, nothing else: BlockComment

## CodeHighlighting — `Sources/CodeHighlighting`

### Module map
- `Builtins/` — bundled resources: one `<language>.txt` per language, `identifier⇥signature` per line
- `Completion/` — the engine: completion: CompletionProvider, LanguageBuiltins, LanguageBuiltins+CardKind
- `Core/` — the engine: CommentKeywords, CustomLanguageDefinition, CustomLanguageStore, EmbeddedMarkupHighlighter, HighlighterCache (one highlighter per language and custom definition, never waiting on a grammar compile; `session(for:)` a HighlightSession only once its grammar is ready), HighlightTheme, SyntaxHighlighter
- `Enums/` — enums with no behaviour beyond their cases and labels: SymbolKind, TokenKind
- `Errors/` — every Error type, one per file: CustomLanguageDefinitionError
- Shared Foundation helpers (`trimmed`, …) come from swift-foundation-extensions, not a local `Extensions/`.
- `Models/` — value types — the shape of a thing, nothing else: CompletionItem, CustomPattern, DefaultTokenColors, DefLocation, GrammarCoverage (+Gaps), InterpolatedStringForm, TemplateExpression, UTF16NewlineScanner
- `Outline/` — the engine: outline: DocumentOutline (the source per language), MarkdownOutline, MarkupOutline (HTML and templates: headings, ids, landmarks, top components, and the outline of their script/style/@code/<%! %> code), NixOutline (bindings, two levels), SOMLOutline (a SOML file's keys, nested by its brackets, three deep), RestructuredTextOutline (section titles by first-appearance level), RegexOutline (+Tables: declaration patterns for languages without a grammar; `clauseWords` for a function whose contract's braces stand before its body), OutlineLines, OutlineNode, OutlineTree, StylesheetOutline; a data file's key tree is `TreeSitterHighlighter+KeyTree`, a plist's `PlistStructure.outlineSymbols` (via `LocatedValue+Outline`)
- `Structure/` — the documents read as ordered structure off the vendored grammars, all as swift-data-converter's `StructuredValue`: YAMLStructure (`value(of:)`, `documents(in:)`, `site(in:path:)`; Unity's `stripped` marker after a document's tag and anchor is parsed as spaces, so the grammar's recovery does not drop the file's first object), TOMLStructure (tables, arrays of tables, dotted keys, every scalar kind), XMLStructure (attributes as `@name`, repeated children gathered into a sequence, text and `#text`, entities resolved), PlistStructure (an XML plist in file order with edit sites; a binary one through the converter's reader); LocatedValue / LocatedBuilder — the one walk that carries ranges, so a reader's tree and its edit sites can never disagree
- `Protocols/` — protocols the module exposes: CodeHighlighter, TokenColorProviding
- `Rules/` — the regex tables behind `SyntaxHighlighter`: RuleTables, RuleTables+Builders, +Declarations (a keyword and the name it declares), +InterpolatedStrings (the ONE helper for strings whose holes stay code), one file per language under `Languages/`, one per family under `Families/`
- `Support/` — CodeHighlighter+Excerpts (`highlightedLines(of:in:attributes:contextLimit:)`: a file's lines coloured as they read in the whole file, with a bounded parse — a PHP search hit far below its `<?php`), ExcerptLines (that line arithmetic: spans, context start, which ranges share a parse), ExcerptSource (a file kept for many excerpts: its text copied once, its lines from an `ExcerptLineIndex` built once off the main thread, each excerpt the query over its own lines; never parses on the main thread, the fallback colours until the session's tree is in; `plainLines` are the same lines uncoloured, asking nothing of either, for a host that draws before the tree lands), ExcerptLineIndex+Text, PaintBuffer (a per-character colour buffer a multi-part paint writes before the storage, once, in order), TemplateTagMemo (a session's template tags, found once per edit in its own UTF-16 mirror; none searched for in a text with no `<#` or `{{`), QuerySourceScanner (tree-sitter query forms), RuleScope (where a scoped rule may match), StylesheetScanner (one pass over a stylesheet), TemplateExpressionScanner (the `{…}` / `{{…}}` expressions of Svelte, Astro and Vue markup), UTF16LineScanner (document lines as UTF-16 offsets), StructureDepth (how deep the structure readers follow nesting — `limit`, the `exceeded` stand-in, and `exceedsLimit(markup:)`, the pre-parse tag count that keeps a deeply nested XML off the grammar's quadratic parse)
- `TreeSitter/` — the engine: treesitter: MutableTree+Runaway (`isRunaway`: a tree whose error node a query would read for seconds; every query checks it first), CodeIndenter, HighlightSession (+Excerpts: `highlightedLines(of:in:attributes:)` from the session's tree, parsed once off the main thread), ProjectSymbolIndex (`skipDirs`, `isExcluded`, and `skipsFolder` for a folder that is noise only where it stands, a game engine's cache), ReceiverInference, SymbolIndex, SymbolOwners, SymbolQueries, SymbolVisibility, TreeSitterHighlighter (+Coverage: a text against its grammar's own symbol table; `requestGrammar(_:)` + `onRequestedGrammarReady`: a grammar a pass must not wait for, compiled in the background — a session's injections and a rendered page's fences)
- `Grammars/` — the vendored grammars; `Grammars/VERSIONS.md` records which upstream version each is, `scripts/check_grammar_versions.py` re-checks them

## Rules

Read `CONTRIBUTING.md` for the folder layout and the pull-request rules.

@CONTRIBUTING.md

## Highlighting accuracy

Every language showcase is checked character by character against Pygments and Shiki by the Sidewatch app repo's
`scripts/highlight-oracle/check-accuracy.sh` (gate entry `highlight-accuracy`); the 6 Oct 2026 pass that brought
it to zero unexplained differences is DONE (`Sidewatch/docs/notes/highlighting-accuracy.md`). A change to a rule
table or query must keep that check at 0 (fix, or add a reasoned entry under `accepted/`) and be timed with
`perf-highlighting.py --ab` (budget: max(0.35 s, 1.5x old) per 300 KB). Tree-sitter `@code` leaves a range
inside a capture to its own colours; `@attribute`/`@annotation`/`@decorator` paint as attributes (type colour),
`@tag.attribute` (markup attribute names) as properties. A stylesheet's selector names (`.card`, `#main`) wear the
function colour in both tiers (the CSS query and the CSS/SCSS rule tables), its property names never the same role.
