# Phase 183 research D: lowercase-name lint, Hex allowlist, OFL, release impact (BRDOC-04)

Read-only research, 2026-11-15, on `main` at ec5b9488 (191 commits ahead of origin, so none of v2.11 has had a CI run).
Scratch prototype (not in repo): a session scratch file (not kept).
Tarballs were unpacked to the scratchpad with `mix hex.build --unpack -o <scratch>` (admin and inbound need `MIX_PUBLISH=true`, as the task sets at `lib/mix/tasks/mailglass.publish.check.ex:408-436`).

## Findings

### F1. The rule and its exceptions (exact text)
- `brandbook/v2/brand.json` `voice.name.rule`: "mailglass, one word, all lowercase, everywhere, including the start of a sentence (reword the sentence if it reads badly). Elixir module names force `Mailglass`; in code, packages and commands it is `mailglass`, `:mailglass` and `mix mailglass.install`." `name.rules[0]` repeats it.
- `voice.name.never`: `Mailglass, MailGlass` ("modules excepted"), `Mail Glass, mail glass` (one word), `MAILGLASS` ("except as a label in a code comment"), "the mailglass platform" (it is a library).
- `toReview[0]` (still "to review" in the book): "README and PRODUCT.md capitalize it in prose; they would need to follow."
- So there is NO sentence-start, heading or title exception. The only exceptions are module names (`Mailglass`, `MailglassAdmin`, `MailglassInbound`) and code/commands. Product `name:` in `mix.exs:28` is `"Mailglass"` (the ExDoc title), no code reads it (grep of tests/lib/scripts for `[:name]` found nothing). `mailglass_admin/mix.exs:21` and `mailglass_inbound/mix.exs:24` use `MailglassAdmin`/`MailglassInbound`, which the module exception covers.
- LENS-FINDINGS section F already says "need an automated lint or it drifts; contract tests that grep the capitalized name can break". No Phase 179-182 decision touches the rule; `PRODUCT.md` has 8 capitalized hits and is owner sign-off (BRDOC-03).

### F2. Corpus inventory (prototype scanner, whole-word `Mailglass`, not a module path, not in code)
Method: markdown with fences, inline code, link targets and URLs removed; `.ex` through `Code.string_to_quoted` and every binary (docs included) with inline code removed.

| Surface | Hits |
|---|---|
| core `lib/**/*.ex` (21 files) | 40 (installer templates 6, install task 4, telemetry 3, webhook router 3, doctor 2, dkim 2, `mix.exs:28` 1, shortdocs/Mix.raise/error text) |
| `mailglass_admin/lib` (9 files) | 14 (suppression_card 6, operator_live 3, surface_nav `aria-label="Mailglass sections"`, records_list/deliveries_list "Mailglass couldn't re-read", copy.ex, shell.ex, gallery_live.ex) |
| `mailglass_inbound/lib` | 2 |
| root/package markdown excluding CHANGELOG and PRODUCT.md | about 80 (guides/webhooks.md 14, b2c-first-adopter 11, operator-incident-support 8, unsubscribe 6, compatibility 6, MAINTAINING 5, README 4 incl. `# Mailglass` H1, ...) |
| CHANGELOG.md (4), mailglass_admin/CHANGELOG.md (2) | history, release-please owned |
| `PRODUCT.md` | 8 (owner sign-off) |
| `.heex` layouts, `priv/gettext`, `brandbook/*.md`, `CLAUDE.md`, `AGENTS.md` | 0 |
- Spot check of 30+ hits found zero false positives; the real false-positive classes are structural, not statistical: module paths in prose (`Mailglass.Config`), `Mailglass.{A, B}` multi-alias, the wire header `Mailglass-Mailable` (`lib/mailglass/compliance.ex:58,67,180`, pinned in `test/mailglass/compliance_test.exs:107-116`), the log label `"[Mailglass] ..."` (`lib/mailglass/telemetry.ex`, a real hit), HTML `<code>Mailglass&#46;Runtime</code>` (`docs/api_stability.md:47`, an entity-encoded dot), and Elixir code held inside strings (installer templates, `use Mailglass.Mailable`).
- Corpus is lint-able in under 1 s (302 `.ex` files parsed in 0.6 s).
- Other lockstep text that capitalizes the name: 44 string literals across `test/`, `mailglass_admin/test`, `mailglass_inbound/test` (e.g. `operator_live_test.exs:487,557,584`, `inbound_live_test.exs:2055`, `phase177_return_navigation_test.exs:104` pins `aria-label="Mailglass sections"`, `operator_incident_support_guide_test.exs:32-33`), `lib/mix/tasks/mailglass.docs.check.ex:303` (required guide phrase "Mailglass still accepts a plain ..."), and the installer golden `test/example/README.md:89,122,137,248,281` (regenerate with `MIX_INSTALLER_ACCEPT_GOLDEN=1`; `installer_golden_gate` is a required lane and publish.check step 1 runs it).

### F3. Prior art inside the repo (copy, do not import)
- `mailglass_admin/test/support/glyph_scan.ex`: AST text extractor for `.ex`/`.heex` (literal_encoder, line numbers, `~H` content, HEEx-comment stripping) used by `glyph_contract_test.exs`. It deliberately SKIPS `@doc/@moduledoc/@typedoc` (line ~63), which the name lint must NOT do (HexDocs prose is the main surface).
- `phase182_words_contract_test.exs` (~58-62): `@rules` list of case-insensitive word regexes run over rendered admin HTML/aria/title for every `ScreenRegistry` state, with planted-violation teeth. One more rule here covers rendered admin text for the cost of one regex.
- `test/scripts/brand_trademark_gate_test.exs` + `scripts/brand_trademark_gate.exs` and `brand_status_marks*`: pure script module loaded with `Code.require_file` plus a hermetic ExUnit file; this is the house template for a repo-wide brand lint (runs under core `mix test`, in `core_deterministic_suite` and, because it sits in `test/scripts/`, in `mix verify.ci_lane_contract` inside `mix_task_tests`; both are in `config/quality/ci_policy.exs` `active_required`).
- `voice_test.exs` only bans exclamations. Credo checks (`credo_checks/`, `.credo.exs`) read `lib` Elixir only, so they cannot see README/guides/mix.exs prose, and a new check also needs `checks_have_tests_test` and config-sentinel upkeep.
- External tools: markdownlint MD044 (proper-names) and Vale substitution rules do exactly "enforce this casing" but are Node/Go binaries, need a SHA-pinned CI action, ignore Elixir heredoc docs and `.ex` strings, and so leave the largest surface (lib prose, 56 hits) uncovered. Not worth a new tool when about 120 lines of Elixir cover all surfaces.

### F4. How `mix mailglass.publish.check` expresses the allowlist
- Golden files `.planning/publish/<pkg>-files.expected` (209 / 92 / 80 lines). `verify_allowlist` (lines 472-496) takes the unpacked tarball file list and fails on ANY added or removed path (`actual -- expected` and `expected -- actual`). So it is an exact set, both directions: "and nothing more" is already enforced for every file, brand assets included.
- Weakness: the golden is generated from the actual list, so it proves "no surprise", not "these are the brand assets". Nothing ties the shipped fonts/OFL/logo to `brandbook/brand.pin.json`.
- `--allowlist-only` (lines 106-128) = build, unpack, compare, denylist only. It runs in PR CI (`ci.yml:376-381`, step "Check package allowlists (all packages)", job `mix_task_tests`) and locally in `mix ci.full` (`mix.exs:433-434`). `test/mailglass/publish/package_allowlist_pr_lane_test.exs` pins that wiring.
- Denylist (lines 523-548): `_build deps .git .gsd .planning .claude .elixir_ls cover node_modules priv/native .env .DS_Store .beam .dump`, admin adds `^assets/`. No pattern for `brandbook/`, `reference/`, `.zip`, `.ttf/.otf`, `.png`, `.html`.
- Required files (`verify_required_files`, 570-642, and `required_file_entries`, 1425-1441; the admin literals are duplicated in `required_files_summary`, 1395-1420): admin needs `priv/static/app.css` (>=1 KB), `mailglass-logo.svg`, and `woff2_count >= 1`. It does NOT require the OFL texts, `favicon.svg`, or six woff2.
- Size gate: sum of unpacked file bytes, warn >4 MB, fail >6 MB (lines 550-568).
- The full run also writes `.planning/publish/<pkg>-publish-summary.json` (`write_proof_summary_file`, 1361-1391), which is committed evidence regenerated by the publish run (`required_files`, `tarball_size`, `woff2_count` live there). Do not hand-edit; running the full check locally dirties them.

### F5. What ships today (measured by unpack, `MIX_ENV=test`, main HEAD)
| Package | `files:` (mix.exs line) | Files | Unpacked bytes | tar.gz estimate | Golden drift |
|---|---|---|---|---|---|
| mailglass | `lib priv/gettext guides mix.exs LICENSE README.md CHANGELOG.md MAINTAINING.md CONTRIBUTING.md SECURITY.md CODE_OF_CONDUCT.md` (485) | 209 | 1,405,176 | ~0.39 MB | none |
| mailglass_admin | `lib priv/static docs .formatter.exs mix.exs README* CHANGELOG* LICENSE*` (238) | 94 | 1,363,455 | ~0.33 MB | **2 files missing from golden** |
| mailglass_inbound | `lib docs .formatter.exs mix.exs README* CHANGELOG* LICENSE*` (165) | 80 | 578,967 | ~0.16 MB | none |
- **Defect to fix in Phase 183:** the admin tarball contains `lib/mailglass_admin/operator/mailer_name.ex` and `lib/mailglass_admin/operator/orphan_count.ex` (added by Phase 182 commits 87435e49 and 7276280e) that `mailglass_admin-files.expected` does not list. `mix mailglass.publish.check --allowlist-only` is therefore RED for admin on HEAD, and `mix_task_tests` will fail the first v2.11 PR. (Inference: CI has not run on these commits; they are unpushed.) Phase 181 already put the fonts/OFL/logo in the admin golden (181-CONTEXT D-14), so the brand-asset part of BRDOC-04 is already true.
- Brand assets in the admin tarball: `priv/static/fonts/{a-display-600,a-mono-400,a-mono-600,ui-400,ui-400i,ui-600}.woff2` (52,508 B), `fonts/OFL-{FunnelDisplay,AtkinsonHyperlegibleNext,AtkinsonHyperlegibleMono}.txt` (13,249 B), `favicon.svg` (790 B), `mailglass-logo.svg` (4,084 B): 70,631 B. Core and inbound ship no brand asset (core README image URLs are absolute GitHub URLs, BRDOC-01; ExDoc logo/CSS are copied into the docs build, not the package).
- Must NOT ship (none does today): `brandbook/` (HTML book, `og-card.png`, v1 assets, `brand.json`, lockups), the brand zip, TTFs, `.planning/`, evidence PNGs, `reference/`. The `brandbook/v2` OFL copies are repo-only.
- Pre-existing "more than brand": the admin `docs/` glob ships internal evidence (`docs/storybook-axe-approved.json` 208 KB, `axe-baseline.json`, `ui-baseline-scores.json`, `phase174-review.md`, `phase175-review.md`). Out of BRDOC-04 scope; see Owner questions (none needed) and Footguns.

### F6. Everything that must move in lockstep when a shipped brand asset changes
1. `mix.exs` `package.files` of that package (only for a NEW top-level path; `priv/static` already covers everything under it).
2. `.planning/publish/<pkg>-files.expected` (generated, never hand-edit; MAINTAINING.md:215-255 protocol).
3. `brandbook/brand.pin.json` `shipped[]` and `owned_dirs` (via `scripts/brand_pin.exs extend`), `test/scripts/brand_pin_test.exs` (fixed set assertions).
4. Admin: `controllers/assets.ex` embedded map, `font_assets_contract_test` (set equality of fonts dir, `@allowed_fonts`, `@font-face` URLs, OFL beside), `assets_test`, `bundle_test`, `glyph_contract_test` (subset bound to pin hashes), `logo_assets_contract_test` (byte-identical to `brandbook/v2`).
5. `lib/mix/tasks/mailglass.publish.check.ex`: `required_file_entries/1` plus the duplicated literals in `verify_required_files` and `required_files_summary`; `denylist_patterns/1`.
6. `scripts/release_policy_content_digest.sh:56-80`: a THIRD hand-copied list ("Keep this allowlist aligned with package.files in the three Mix projects"), used by the protected candidate-digest. No test ties it to `files:` or to the goldens. It matches `mailglass_admin/priv/static/*` (nested paths match), so brand assets are already covered, but a new top-level shipped path would silently be outside the digest.
7. `.planning/publish/<pkg>-publish-summary.json`: regenerated by the publish run only.
- NOT a lockstep participant: `.github/workflows/publish-hex.yml` (only invokes `mix mailglass.publish.check --package X`, lines 282-299, no file list); `scripts/validate_repository_truth.exs` (hashes ledger rows, not file content; the recorded hashes already differ from the files).

### F7. OFL compliance
- The three bundled texts (`brandbook/v2/OFL-*.txt`, byte-identical copies in `mailglass_admin/priv/static/fonts/`) carry the copyright line ("Copyright 2024 The Funnel Project Authors", "2020-2024 The Atkinson Hyperlegible Next/Mono Project Authors") and the full OFL 1.1 text. None declares a Reserved Font Name (the only "Reserved Font Name" hits are the license's own definition at line 33). Upstream metadata was not re-fetched; the shipped text is what compliance rests on.
- OFL 1.1 conditions that matter: each copy of the Font Software must carry the copyright notice and license text (stand-alone file is allowed); no selling the fonts by themselves; modified versions may not use a declared RFN. Subsetting to woff2 is a modification but needs no rename with no RFN.
- The tarball ships woff2 and OFL txt in the same directory: satisfied. `font_assets_contract_test.exs:392-396` already asserts the three OFL files sit beside the fonts, and `assets.ex` embeds the woff2 bytes at compile time (the OFL files stay in `priv/static/fonts` in `deps/` and in a `mix release` priv copy).
- `mix.exs` metadata check pins `licenses == ["MIT"]` (`verify_metadata`, ~710). Keep it; the code is MIT, the fonts carry their own OFL file. An optional README "Fonts" note naming the three families and the OFL files is helpful, not required.
- Core vs admin: only admin serves a UI, so fonts belong ONLY in admin. Putting them in core would add 66 KB to every adopter for nothing, break the "core holds its own hardcoded email defaults" boundary (181-CONTEXT D-21), and need `priv/static` in core `files:` (commit-kind and digest churn). No benefit; reject.

### F8. Release mechanics
- `release-please-config.json`: core `.` claims every path outside `exclude-paths` (`.github .gitignore .gsd .planning brandbook ci dev mailglass_admin mailglass_inbound prompts reference scripts test test_js`). Not excluded: root `docs/`, `config/`, `credo_checks/`, `components/`, `.impeccable/`, `PRODUCT.md`, `AGENTS.md`, `Makefile`. `.impeccable/config.json` is tracked.
- `scripts/guard_release_trigger.sh` (lines 18-70): only `feat`/`fix`/`!` are checked, and only fail when EVERY changed path is non-shippable: guarded prefixes `brandbook/ .planning/ prompts/`, any `*.md`, `docs/ guides/` trees, `test/` trees. `mix.exs`, `lib/`, `priv/static/`, `.impeccable/*.json`, `scripts/*.sh` are NOT classified, so a `feat:` touching only `.impeccable/config.json` passes the guard and, because core claims the path, would cut a phantom core release. `Release-As:` footer is the escape hatch.
- Squash-merge: the PR title is the commit kind, so the highest-impact commit in a PR decides, not each commit. `pr-title.yml` accepts feat fix docs style refactor perf test build ci chore revert, scope optional.
- Changing a package `files:` list is a `mix.exs` edit, so by the guard it is "shippable by path" but not bump-typed unless labelled `feat`/`fix`. MAINTAINING.md:251 confirms an allowlist-only commit (`.planning/`) is not release-triggering. Phase 183 likely needs NO `files:` edit at all (globs already cover every brand asset).

## Candidates

### Lint
- **L1 (recommended, reversible).** Pure module `scripts/brand_name_lint.exs` (`Mailglass.BrandNameLint`, `Code.require_file` pattern, CLI `mix run --no-start scripts/brand_name_lint.exs check`, exit 1 on findings) plus hermetic `test/scripts/brand_name_lint_test.exs` that (a) scans the real corpus and asserts zero findings plus a floor on files read per surface, (b) runs the teeth cases. Required lanes: `core_deterministic_suite` and `mix_task_tests` (`verify.ci_lane_contract`). No dep, no workflow edit, no `ci_policy` edit.
- **L2 (reject, reversible).** Credo check LINT-13: lib-only, cannot see markdown/mix.exs, extra boilerplate tests.
- **L3 (reject, costly).** markdownlint MD044/Vale/codespell: new SHA-pinned action and toolchain, blind to `.ex` prose.
- **L4 (recommended add-on, reversible).** One `{:capitalized_product_name, ~r/(?<![\w.-])Mailglass(?![\w.-])/u}` rule in `phase182_words_contract_test.exs` `@rules` (rendered text, aria, title across all `ScreenRegistry` states; runs in `support_contract_admin`). Catches text assembled from data that the source scan cannot see. Needs its own planted-violation case.
- **L5 (recommended, reversible).** Exemptions as a data list of `{path, reason}` in the script with a rot check (an entry that no longer matches anything fails), no inline `lint:ignore` markers.

### Allowlist
- **A1 (required, reversible).** Regenerate `.planning/publish/mailglass_admin-files.expected` per MAINTAINING.md (adds the two Phase 182 lib files). Re-run `--allowlist-only` for all three; expect `conflict=0`.
- **A2 (recommended, reversible).** New core test `test/mailglass/publish/brand_asset_allowlist_test.exs`: for each package, the golden's brand-class paths (`*.woff2`, `OFL-*`, `*.svg`, `favicon.*`, `*.ico`, `*.png`, fonts dir) must equal the `brand.pin.json` `shipped[]` entries whose `to` sits under that package dir, plus the two admin logo/favicon files (pinned under `brandbook/v2`, compared by name to `priv/static`); no golden path may start with `brandbook/`, `reference/`, `.planning/`; core and inbound goldens contain zero brand-class paths. This turns "fonts, OFL texts, logo and nothing more" into a bidirectional machine check against the pin (single source), without parsing the Mix task.
- **A3 (recommended, reversible).** Small `publish.check` hardening: admin `required_file_entries` += the three OFL texts and `priv/static/favicon.svg`; `woff2_count` must equal 6 (read the number from one module attribute, remove the duplicate literals); denylist += `^brandbook/`, `^reference/`, `\.(zip|ttf|otf)$`. Commit kind `chore(publish):` (the task ships in core `lib/`, so a `feat`/`fix` would cut a core release).
- **A4 (recommended, reversible).** Add a test that every path in each golden (minus `hex_metadata.config`) is selected by the `case` patterns in `scripts/release_policy_content_digest.sh` (close the unguarded third copy).
- **A5 (defer, costly).** Trim the admin `docs/` glob to the files ExDoc extras need (drops about 230 KB of evidence JSON/reviews). It changes what adopters receive, touches `docs_contract` pins and the digest; not a brand asset; not BRDOC-04.
- **A6 (reject, one-way-ish).** Fonts in core; `licenses: ["MIT","OFL-1.1"]` (breaks the metadata check and tells Hex tooling the package is dual-licensed code).

### Commit kinds
- **C1 (recommended).** Lint script, tests, goldens, pin tests: `test(brand):` / `chore(brand):` (paths in core `exclude-paths` or non-shippable; no bump).
- Rewording markdown (README, guides, MAINTAINING): `docs:`. Core `lib` moduledoc/shortdoc/message/template wording and `mix.exs` `name:`: `docs(core):` (or `refactor(core):`), not `fix`, so core does not become a "fix" release because of casing; errors are matched by struct, never by message (CLAUDE.md). Admin UI strings: `fix(admin):` (operator-visible, same kind as the Phase 182 commits that already make admin releasable). `publish.check` edits: `chore(publish):`.
- `.impeccable/` and `PRODUCT.md` (BRDOC-03): `docs:`/`chore:`, never `feat`/`fix` (the guard cannot protect `.impeccable/*.json`).

## Recommended set (one coherent package)
1. L1 + L5, scope as below, plus L4 in the admin words contract.
2. Scope (scan): root `README.md MAINTAINING.md CONTRIBUTING.md SECURITY.md CODE_OF_CONDUCT.md CLAUDE.md AGENTS.md`; `guides/**`, `docs/**`; `mailglass_admin/{README.md,docs/**}`; `mailglass_inbound/{README.md,docs/**}`; `brandbook/*.md`, `brandbook/copy/*.md`; every `.ex`/`.exs`/`.heex` string and doc (docs INCLUDED) under `lib/`, `mailglass_admin/lib`, `mailglass_inbound/lib`; the three `mix.exs`; `priv/gettext/**`. Exempt with reasons: `CHANGELOG*.md` (history plus release-please writes it, so a failure on a bot-authored release PR would have no human to fix it), `.planning/**`, `prompts/**`, `test/**`, `reference/**` (frozen baselines), `brandbook/v2/**` and `brandbook/index.html` (pinned/retired book), `PRODUCT.md` as `pending owner sign-off (BRDOC-03)` with a rot check so the exemption dies the moment the file is clean. Source comments are not scanned (the book allows `MAILGLASS` in a comment and comments are not adopter-facing).
3. Detector (all case-sensitive except two-word): `(?<![\w.:/@-])(Mailglass|MailGlass|MAILGLASS)(?!\w|\.[A-Za-z_{]|-Mailable)`, plus `\b[Mm]ail [Gg]lass\b` and the phrase "the mailglass platform". Strip before matching: fenced blocks, inline code (single and double backtick), `<code>`/`<pre>` bodies, link destinations and bare URLs, HTML comments, `iex>`/`...>` lines and 4-space-indented code in docs; skip a string line that starts with `alias|import|require|defmodule|use Mailglass`. Prose that must mention a wrong form uses a code span.
4. A1 + A2 + A3 + A4 in one `chore(brand)`/`test(brand)` plan; the wording sweep (about 57 source hits, about 80 markdown hits, 44 test literals, installer golden) in a second plan; `docs.check` phrase and `operator_incident_support_guide_test` move with the guides.
5. Phase 183 proof run: `mix mailglass.publish.check --allowlist-only` (all) green; then the full `mix mailglass.publish.check` once per package outside CI only if the executor restores `.planning/publish/*-publish-summary.json` afterwards (`git checkout --`) and deletes untracked `_publish_check/` dirs.

## Teeth (mutation-proof; every detector is a pure function of text)
Must be flagged (planted): `Mailglass is a library` (sentence start); `# Mailglass` heading; `uses Mailglass.` (sentence-final period, not a module path); `Mailglass Admin`; `Mailglass's`; `MailGlass`; `MAILGLASS` in prose; `Mail Glass`; `the mailglass platform`; `aria-label="Mailglass sections"` inside a `~H`; a `@moduledoc` heredoc line; a `Mix.raise` string; a bare `Mailglass` after an installer-template comment `# Mailglass admin routes`; `Mailglass-powered`.
Must pass (clean controls): `` `Mailglass.Config` ``; fenced `use Mailglass.Mailable`; `defmodule Mailglass do` and `deps: [Mailglass]` (not binaries); unbackticked `Mailglass.Outbound` and `Mailglass.{Adapters, Message}`; `MailglassAdmin`; `Mailglass-Mailable`; `X-Mailglass-Foo`; `MAILGLASS_TIMEOUT`; `<code>Mailglass&#46;Runtime</code>`; URL `https://hex.pm/packages/Mailglass`; lowercase `mailglass` everywhere; a `# MAILGLASS` comment.
Rot and vacuity: an exemption with no match fails; scan fails if it reads fewer than N files per surface (README, guides, each package lib, each mix.exs); the findings list prints `path:line`.
Real-corpus mutation (record in the plan summary, per METHODOLOGY): in a tmp copy (not the repo) change `# mailglass` back to `# Mailglass` in README, one guide sentence, one `@moduledoc`, one admin `body=` string; each must turn the lint red. A2: delete one OFL line or add a `Stray.ttf` line to a copy of the golden string and expect a named failure.

## Adversarial pass
- "Sentence start in markdown is fine, tell authors to capitalize": contradicts the book ("including the start of a sentence"). The lint has no sentence-start allowance. Author fix is rewording; that is the book's own instruction.
- Break L1 with `Mailglass` split across an interpolation (`"#{x}Mailglass"`): the AST gives one fragment `"Mailglass"` preceded by nothing, so it is flagged; a lookbehind on `\w` would need the preceding fragment, which is a real edge but only affects fragments glued to an identifier (none in corpus). Accepted.
- Break the scanner with a doctest line `iex> Mailglass.deliver(x)`: `.d` follows, passes. With `iex> Mailglass |> ...`: stripped by the `iex>` rule.
- Break with generated host code in installer templates (`alias Mailglass`): covered by the line-start rule; verified templates currently hold only comment/doc hits.
- Break with release-please: a future bot-written CHANGELOG line may contain "Mailglass" (commit subjects); including CHANGELOG would red the release PR and could strand the ledger (CLAUDE.md "fail-closed" history). Hence exempt.
- Break with the 44 test literals: after rewording, `refute html =~ "No current Mailglass match"` (e.g. `phase175_prohibition_contract_test.exs:122`, `operator_live_test.exs:550,577`) becomes vacuously true, silently losing teeth. The sweep must change the refute strings to the new wording, not just the asserts.
- Break the docs lockstep: `mailglass.docs.check` requires the literal "Mailglass still accepts a plain ..." (`lib/mix/tasks/mailglass.docs.check.ex:303`) and `operator_incident_support_guide_test.exs:32-33` require the headings; rewording `guides/` without them reds `docs_contract`/`verify.docs.contract`. The inbound `docs_contract_test` and README pins also read prose.
- Break A2: golden paths can be perfect while the real tarball differs only if `files:` is edited and the golden is not; the PR lane already runs `--allowlist-only`. A2 reads goldens (hermetic), so it cannot see a tarball that disagrees with its golden, but `--allowlist-only` can, so the two are complementary and neither alone suffices.
- Break "nothing more": goldens allow `docs/*.json` evidence and `lib/` additions by design. A2 deliberately limits "nothing more" to brand-class files and forbidden roots; it does not claim the whole admin tarball is minimal (see A5).
- Break A3 denylist: `^brandbook/` can never match today (not in any `files:`), so it is only a guard against a future glob; it needs the unit-style proof via A2 because `denylist_patterns/1` is private and the Mix task has no direct unit test. Mutation proof for A3 must run in a copy of the repo (the task uses `File.cwd!`).
- Break the OFL story: an `.ico`/PNG favicon added in Phase 183 (181 D-16 deferred it) would land under `priv/static/` where D-18 forbids an owned dir (root also holds `app.css`, `hooks.js`); it needs its own owned subdir (e.g. `priv/static/icons/`) or per-file pin entries, an `assets.ex` route, and a golden line, or `brand_pin` set-equality reds.
- Break by ExDoc CSS placement (BRDOC-02): a stylesheet put under `mailglass_admin/docs/` or `mailglass_inbound/docs/` would SHIP in the tarball (`docs` is in `files:`), drifting the golden. Keep ExDoc assets under `brandbook/` (non-shipping), referenced `../brandbook/...` like the existing `logo:`.

## Footguns
- `mix mailglass.publish.check` (full) writes `.planning/publish/*-publish-summary.json`; `fail_step` exits before cleanup, leaving untracked, non-gitignored `_publish_check/` dirs (verified: `git check-ignore` finds no rule). `gsd-sdk commit` sweeps dirty `.planning`; restore and delete before committing.
- Admin/inbound `mix hex.build` refuses without `MIX_PUBLISH=true` ("Dependencies excluded from the package").
- `test_exceptions.exs` is line-keyed: add new test files, do not insert above existing `@tag :skip`; edits to existing admin tests are safe (core/inbound only listed) per 181 D-08 but rerun `scripts/check_test_exceptions.sh`.
- Admin bundle coupling: changing admin lib strings does not touch `app.css`, but `before_catalog_manifest_test` and `superseded.json` only move on bundle/root-layout changes (181 D-20); the wording sweep must not touch `root.html.heex` (it has 0 hits) so no marker update is needed.
- Wire header `Mailglass-Mailable` is a public contract (`compliance_test.exs`); do not rename it with the sweep. The `[Mailglass]` Logger label in `telemetry.ex` is safe to lowercase but check `api_stability.md` for a documented log format first.
- Installer templates feed `test/example/README.md` goldens and the required `installer_golden_gate`; lowercase them with the golden regenerated in the same commit.
- `.impeccable/` and `PRODUCT.md` are core-claimed paths outside `exclude-paths`; consider adding `.impeccable` to `exclude-paths` in a standalone `chore:` PR (config edits are their own reviewed PR).
- Never cite an advisory lane as proof; the lint and A2 run in `core_deterministic_suite` and `mix_task_tests`, and L4 in `support_contract_admin`.

## Owner questions
None that are genuinely strategic. The lowercase rule, the fonts-in-admin-only placement and the MIT-only metadata all have settled precedent (brand book, Phase 181 D-14/D-18, `verify_metadata`). Only note for sign-off bookkeeping: `PRODUCT.md` stays exempt-with-expiry until BRDOC-03 is approved.
