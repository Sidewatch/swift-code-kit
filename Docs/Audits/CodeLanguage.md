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
- Nothing to fix in this package.

## Logic review — 18 Sep 2026 (every source and test file, line by line)

Nothing to fix. Checked: `detect(filename:)`'s ladder (exact name → `Dockerfile.*` / `.env.*` prefixes →
compound extension → last extension → one wrapper suffix stripped and retried), its degenerate inputs
(`""`, `"."`, `"a."` never reach `index(before:)` on an empty string, because the `if let` binds the dot
first), the two compound keys not overlapping (a dictionary scan would otherwise decide by hash seed —
`testCompoundKeysDoNotOverlap` guards it), and every metadata row's comment tokens against the language
(Ruby's `=begin`/`=end`, Lua's `--[[ ]]`, Pascal's `{ }`, Julia's `#= =#`, Nim's `#[ ]#`, PowerShell's
`<# #>`, Lean's `/- -/`, XQuery's `(: :)`, PlantUML's `/' '/`, Velocity's `#* *#`, the template
languages' fences; Zig, Python, Cairo, Prisma, Q#, Gleam and CUE correctly carry no block comment).

## Known non-issues (do not "fix" these again)

- `.rt` is Rattle. Other tools have used the extension (React Templates, retired); names alone decide, and Rattle is the
  one in use.
- `.plist` detects as XML while `.entitlements` detects as the `plist` language; both highlight through
  the XML grammar, and the XML answer for `.plist` is deliberate (binary plists exist).
- A Roblox project may keep Luau in `.lua` files (Rojo accepts both); detection reads names only, so those stay Lua
  and highlight through Lua's grammar. `.luau` is Luau.
- Ruby's `=begin` / `=end` must start a line, so Toggle Block Comment produces a form Ruby rejects when
  wrapped inline; the token pair is still the right metadata.

## History

- 17 Sep 2026 — full audit (app + all 20 libraries), Claude with David.
- 18 Sep 2026 — logic review (every source and test file, line by line), Claude with David.
- 27 Oct 2026 — Luau (`.luau`) and Godot Resource (`.tscn`, `.tres`, `.escn`, `.godot`, `.import`, `.gdextension`,
  `.gdnlib`, `.gdns`, `export_presets.cfg`, `override.cfg`) added; any other `.cfg` stays INI. The "GENERATED — edit
  the generator" headers on `Language.swift` and `Language+Metadata.swift` were removed: no generator exists in any
  repository, and every language has been added by hand.
- 2 Dec 2026 — files written in .gitignore's pattern syntax detect as Git Ignore: `.distignore` (WP-CLI's
  dist-archive), `.stylelintignore`, `.vscodeignore`, `.helmignore`, `.slugignore`, `.cfignore`, `.ebignore`
  (`DetectionEdgeCaseTests`).

- 20 Dec 2026 — `Language(fenceTag:)` reads the other names people write (`golang`, `shell`, `docker`, `c#`, `objc`, `python3`…), Pandoc's `{.php}`, and cuts what a site adds (`rust,no_run`, `js:app.js`); `Language.fenceName(_:)` is that word. Mutant killed: no aliases.
- 22 Dec 2026 — SOML (`.soml`), Rattle (`.rt`) and AnTT (`.antt`) added, with their comment forms, symbols and fence
  names (`RattleAndSOMLDetectionTests`).
- 31 Dec 2026 — Blood (`.blood`) added, with its line comment, symbol and fence name; it has no block comment
  (`BloodDetectionTests`).
- 22 Dec 2026 — Processing sketches (`.pde`) detect as Java and Arduino sketches (`.ino`) as C++ (`SketchDetectionTests`).
  A sample of each was painted through `HighlightRoles`: functions, types, strings, numbers and comments all coloured with
  no class around the code. Known gap: in Processing's `#FF8800` the digits are coloured and the `#` is not.
