# Phase 183 research C: design-system docs, `.impeccable` config, owner sign-off drafts (BRDOC-03)

Researched 2026-11-15 against `main` at ec5b9488. Nothing outside this file was edited.

## Findings

**F1. `design-system.md` already exists; impeccable wants a different file.**
- `mailglass_admin/docs/design-system.md` (235 lines) is shipped in HexDocs extras (`mailglass_admin/mix.exs:251,258`) and is pinned by tests: `mailglass_admin/test/mailglass_admin/token_parity_test.exs:249-283` (asserts the literal sentence "brandbook/brand-book.md owns identity and voice", `base-200 | White #FFFFFF | Roast Surface #2A211B`, "14/16/20/28px", "Historical screenshots and visual scores"), `mailglass_admin/test/mailglass_admin/operator/health_overview_test.exs:469`, and `test/mailglass/docs_contract_test.exs:546` ("resolved and proven in v2.1 Phase 139", "admin asset hard load").
- Phase 181 deliberately did only false-value corrections there and pushed "design-system.md prose beyond the token table" to Phase 183 (`.planning/phases/181-brand-v2-tokens-fonts-and-logo/181-CONTEXT.md` D-23 and line 132; `181-VERIFICATION.md:135`). So the literal reading of BRDOC-03 is a prose rewrite of that file.
- The file has NO mention of Funnel Display, Atkinson, the status marks, the status words, or the logo. It still says brand "metaphor 'clarity through panes'" and "Espresso-tinted" shadow without a v2 source. `mailglass_admin/assets/css/app.css:165` already loads `Funnel Display` 600 only.
- Impeccable (skill at `~/.claude/skills/impeccable`, `reference/document.md`, `reference/doctor.md`) reads root **`DESIGN.md`** (exact name; `impeccable doctor --json` on this repo reports `designPath: null`) plus sidecar **`.impeccable/design.json`** (schemaVersion 2). A root `design-system.md` is invisible to it. Format: optional YAML frontmatter (`colors`, `typography`, `rounded`, `spacing`, `components` only; no `motion`/`shadows`/`breakpoints` groups) then up to eight sections in fixed order and exact headings: Overview, Colors, Typography, Layout, Elevation & Depth, Shapes, Components, Do's and Don'ts. Frontmatter is normative; do not restate a hex in prose with a different value. `{colors.x}` refs; component sub-tokens limited to 8 props.
- Once DESIGN.md exists the detector rules `design-system-color|font|font-size|radius` switch on (I confirmed in a scratch dir: a hex or font outside the frontmatter is flagged). `impeccable detect --no-design-system` and `--no-config` disable it.

**F2. `.impeccable/config.json` exists and is committed; `hook.cache.json` is local machine state.**
- Tracked: `.impeccable/config.json` (`buildPath: "code"`, one `detector.ignoreValues` entry) and `.impeccable/live/config.json`. `.impeccable/hook.cache.json` is listed in `.git/info/exclude`, not `.gitignore`, so it is invisible to git by a per-clone rule only. Never edit or commit it.
- Skill rule (`reference/hooks.md:111`): never hand-edit config.json; use `impeccable ignores ...` / `impeccable hooks ...`. I verified in a scratch repo that `ignores remove-value overused-font inter` then `ignores add-value overused-font inter --file "<glob>" --reason "..."` yields `{"rule","value","files":[glob],"createdAt","reason"}`.
- Valid keys seen in the skill: `buildPath` (`comp|code`), `detector.{ignoreRules,ignoreFiles,ignoreValues,extensions,designSystem.enabled}`, `hook.{enabled,quiet,auditLog,perEditRules}`, `stalenessCheck`, `projectRoots`. There is no "designSystem path" key; the path is fixed (`DESIGN.md`).

**F3. The stale `inter` ignore is masking a real v1 leftover.**
- Current entry reason: "brandbook/brand-book.md Typography prescribes Inter ...; CLAUDE.md requires these established brand faces." Both citations are v1.
- `impeccable detect --no-config lib/mailglass/compliance/unsubscribe_html/state.html.heex` flags `overused-font` at line 13 (`font-family: Inter, system-ui, sans-serif`); with the config it is silent. That recipient-facing core page also hard-codes v1 `#F8FBFD`/`#0D1B2A` (lines 11-12). The admin CSS and brandbook/tokens.css are clean without the ignore. Other "inter" hits are English words or historical text (`assets_test.exs:54` retired-font probe, `brandbook/index.html`, `brandbook/brand-book.md`, `prompts/`).
- Facts needed for a decision: 181 kept "the host's email defaults exactly as they were"; core ships no font files; PRODUCT.md says the unsubscribe GET page is only to get truthful/accessible fixes.

**F4. Brand v2 contradicts CLAUDE.md and PRODUCT.md in more places than palette and fonts.**
- CLAUDE.md lines 27 (sealed-flap brand canonical), 66-72 (v1 palette, Inter/Plex, "Source of truth: `brandbook/brand-book.md`"), 140 (`CI runs git diff --exit-code`: false, the gate is `mix mailglass_admin.assets.build --check`; owed per 180 CONTEXT D-05 and 181 CONTEXT line 133).
- PRODUCT.md "Brand Commitments" (tagline "Mail you can see through.", "sealed-flap identity has a recorded maintainer decision", "this record does not ... establish a new visual system") plus 9 prose uses of capitalised "Mailglass" (counted: 8 + 1 sentence-final).
- `brandbook/v2/brand.json`: `retired` lists the sealed-flap mark, "Mail you can see through." and Inter/Plex; `rules[0]` "mailglass: one word, all lowercase, even at the start of a sentence" (modules excepted); `toReview` says PRODUCT.md's brand line "is superseded"; tagline is "See your email before it ships. Trace it after."; `voice.terms` says screens say "email" and avoid "mailable"/"message" (conflicts in tone with CLAUDE.md "Avoid Email alone", which is a code-level rule: the patch must scope, not delete, the seven nouns); status words Sent/Delivered/Delayed/Failed/Not sent are words first, marks support them (`rules[2]`).
- **`brandbook/brand-book.md`, `brandbook/README.md` and `brandbook/index.html` are still the v1 book** (Ink/Glass/Inter, "sealed"/"Mist pane"). 181 D-03 calls the HTML "retired v1 book pages". The admin guide and CLAUDE.md both still name `brand-book.md` as the source of truth. The v2 truth is `brandbook/v2/brand.json` (pinned, `brand.pin.json`) + `brandbook/tokens.json|css` (hand-maintained, parity-proved against the bundle and brand.json; tokens.json meta states "no generator", D-03).

**F5. Precedents for derive-and-check exist.** `scripts/brand_status_marks.exs` + `test/scripts/brand_status_marks_test.exs`, `test/scripts/brand_pin_test.exs`, `test/scripts/brand_trademark_gate_test.exs`: hermetic ExUnit contract tests with committed JSON as truth. 181 rejected a token generator on cost (about 120 hand lines vs a second `--check`).

**F6. Release-path facts.** Core is rooted at `.` and `release-please-config.json` `exclude-paths` does NOT list `CLAUDE.md`, `PRODUCT.md` or a root `DESIGN.md`; these land in the core package's path claim. The commit must be a non-shippable kind (`docs(brand):`), never `feat`/`fix`. `.planning` is excluded. Archive moves `.planning/phases/NNN-*` (memory: 58 path-coupled tests broke at v2.7 archive), so a sign-off artifact must not live under `.planning/phases/`.

## Candidate recommendations

### Q1. Design-system content and source

| # | Candidate | Reversibility |
|---|---|---|
| A | Root `DESIGN.md` (impeccable format, compact) + `.impeccable/design.json` sidecar + rewrite prose of `mailglass_admin/docs/design-system.md`; both link brandbook as source | reversible |
| B | Only rewrite `mailglass_admin/docs/design-system.md`; leave impeccable with no DESIGN.md | reversible |
| C | Create root `design-system.md` as the requirement spells it | reversible (but dead weight: impeccable ignores it, and a third design doc forks truth) |
| D | Generate DESIGN.md frontmatter from tokens.json via a new script with `--check` | costly (second generator; 181 D-03 rejected the same trade) |
| E | Link-only DESIGN.md (frontmatter empty, prose points at brandbook) | reversible but useless: detector gets no tokens, humans get no summary |

Hand-written vs generated vs link-only, answered: **hand-written with a machine parity test** (A) matches D-03. The DESIGN.md frontmatter is about 50 lines and a test proves it equals `brandbook/tokens.json`; no generator, no second `--check`. Link-only fails because impeccable's design-system rules need declared tokens. Full generation costs more than the drift it prevents.

Content split (no duplicated truth):
- `DESIGN.md` (root, who: impeccable agents + humans skimming): frontmatter light-theme tokens by role (background/surface/text/text-muted/accent/border/status-delivered|delayed|failed, display/body/mono typography entries, rounded sm/md/lg/full, spacing xs..2xl as in tokens.json). Prose: Overview with a named north star taken from `brand.json` `idea.line` (suggest "Two Panes, One Email"; do not ask the owner, per the Decision Policy), Colors by role with dark counterparts named (Roast/Bone/Bright Glass) and a Named Rule for accent discipline, Typography (Funnel Display 600 for headings, never ids; Atkinson Hyperlegible Next 400/600 body; Atkinson Hyperlegible Mono for ids/addresses/headers/code; no arrows glyphs), Layout (mobile-first, 4px grid, 44px targets), Elevation (flat, borders first, overlay shadow modals only), Shapes, Components (status mark + word pairing; five words Sent/Delivered/Delayed/Failed/Not sent), Do's and Don'ts (no glassmorphism, no tagline inside the logo, word always beside mark, lowercase name, no purple/pink retired palette, no sealed-flap). Everything cites `brandbook/v2/brand.json` and `brandbook/tokens.json`, never `brand-book.md`.
- `.impeccable/design.json` sidecar: schemaVersion 2, `extensions.colorMeta` (canonical + dark counterpart per role), `extensions.motion` (the six named motions from the admin guide), `narrative` copied verbatim from DESIGN.md. Components list minimal (2-4 real ones). Derive, do not invent.
- `mailglass_admin/docs/design-system.md` stays the implementation-mechanics guide (Tailwind/daisyUI mapping, token layers, conformance checklist, review surfaces). Rewrite only: opening ownership paragraph (point to brand.json + tokens, not `brand-book.md`), a Typography/fonts section (three faces, which Tailwind utilities, the 400/600 rule already there), a Status marks and words section (reads `brandbook/status-marks.json`), Logo/typemark note, accent-rule wording. Keep every substring pinned by the three tests above or update the test in the same commit.

Machine checks (new `test/scripts/brand_design_md_test.exs`, hermetic, no network):
1. `DESIGN.md` exists at repo root, exact case; frontmatter parses with a ~15-line restricted `key: "value"` reader (no YAML dep); section headings are exactly the canonical subset in canonical order.
2. Every frontmatter colour/typography/rounded/spacing value equals the resolved `tokens.json` value (resolve `{palette.x}` aliases as `token_parity_test.exs` does). Refute the six v1 hexes and `Inter|Plex` anywhere in DESIGN.md, sidecar and the admin guide except inside a clearly marked "retired" sentence (use `brand.json` `retired` as the oracle).
3. Every `#RRGGBB` anywhere in DESIGN.md is a `tokens.json` palette hex (catches v1 leakage and typos).
4. Sidecar parses, `schemaVersion == 2`, every `colorMeta` key exists in the frontmatter, `narrative.dos/donts` equal the DESIGN.md bullets.
5. Status words list in DESIGN.md equals `brandbook/status-marks.json` words.
6. No file in DESIGN.md/admin guide/sign-off drafts names `brandbook/brand-book.md` as a source of truth.
Executor-run, recorded in SUMMARY (needs the cached engine, not CI): `impeccable doctor --json` returns `findings: []`; `impeccable detect` over the admin UI surface set shows only justified findings.

### Q2. The `inter` ignore

| # | Candidate | Reversibility |
|---|---|---|
| 1 | In this phase, via the CLI: `ignores remove-value overused-font inter`, then `ignores add-value overused-font inter --file "lib/mailglass/compliance/unsubscribe_html/**" --reason "recipient-facing unsubscribe page still v1 inline CSS; brandbook/v2/brand.json retires Inter; tracked as <todo>"` | reversible |
| 2 | Remove the ignore and fix the unsubscribe page to v2 values now | costly (touches a compliance surface and its tests, outside BRDOC-03; 181/PRODUCT.md say email/host defaults and the unsubscribe page keep their behavior) |
| 3 | Leave the ignore as is and put it in the owner draft | reversible but wrong: it is tool config, not owner-gated; leaving it hides a real finding and cites a v1 CLAUDE.md |
| 4 | Remove with no replacement | reversible, but the hook then nags on every edit of that file |

Decision: **#1, in this phase** (BRDOC-03 names the config). The reason string must cite `brandbook/v2/brand.json` (`retired`), not CLAUDE.md, because CLAUDE.md is not yet changed. Also add a todo under `.planning/todos/` for "unsubscribe page v1 inline CSS" so the file-scoped ignore has an owner and an exit. Contract (in the same test file): parse `.impeccable/config.json`; no `overused-font` entry may be global (must carry `files`) and no `reason` may cite `CLAUDE.md`/`Inter Tight`/`Plex`; `buildPath` is `comp|code`; every `files` glob matches at least one tracked file (a stale glob is a silent unmask).

### Q3. Owner sign-off drafts

Location: `.planning/research/brand-v2-adoption/owner-signoff/` (survives milestone archive; not under `.planning/phases/`). Files:
- `CLAUDE.md.patch` and `PRODUCT.md.patch`: unified diffs, `--- a/CLAUDE.md` / `+++ b/CLAUDE.md` headers, `-p1`, produced from a throwaway `git worktree` (edit there, `git diff > file`, remove worktree) so the real files are never touched.
- `SIGNOFF.md`: runbook + per-hunk table (old line, new line, reason, `brand.json` path/key that justifies it) + exact commands + status line.
- `STATUS` (single word file: `pending` or `applied`) read by the test.

Patch content (the whole decision surface):
- CLAUDE.md: line 27 brand paragraph (v2 adopted Phase 181-182; sealed-flap retired; pointer to `brandbook/v2/brand.json` as the brand source; `brand-book.md` marked v1/retired); lines 66-72 palette (Sand #F6F1E8, White, Espresso #2A1D17, Deep Glass #0A6488, Sand Line #DDD3C4, Muted Espresso #665850 light; Roast/Bone/Bright Glass dark; values copied from `tokens.json`), typography (Funnel Display 600 headings; Atkinson Hyperlegible Next body; Atkinson Hyperlegible Mono ids/code; weights 400/600), "Source of truth" repoint to `brandbook/v2/brand.json` + `brandbook/tokens.json|css` + `DESIGN.md`; add the lowercase rule ("mailglass" all lowercase in prose, `Mailglass` only in module names) and the status-words-first rule; scope Domain Language ("seven nouns apply in code and APIs; operator screens say email/delivery timeline per `brand.json` `voice.terms`"); correct line 140 to name `mix mailglass_admin.assets.build --check`; note the tagline change. Keep the fifteen-odd hardwired line count growth small; CLAUDE.md is read every session.
- PRODUCT.md: rewrite only "Brand Commitments" (v2 tagline, retired sealed-flap, v2 faces/palette pointers to DESIGN.md, keep the "tool identity vs host sender identity" paragraph), and lowercase the 9 prose "Mailglass" (leave `Mailglass Admin`? decision: brand says one word all lowercase, so "mailglass admin" in prose or "the admin"; use "the admin" where it reads better). Do not touch product facts, users, constraints, or the `<!-- impeccable:product-schema 1 -->` marker (impeccable parses it).

Machine checks (same test file, hermetic, `System.cmd("git", ["apply","--check", ...])` which never writes):
1. `git apply --check` of each patch against the current working tree passes (rot detector: any edit to a touched region fails the PR that made it, forcing a patch refresh. Mitigation of friction: patches carry only 3 lines of context and cluster in the brand sections, so unrelated CLAUDE.md edits (release mechanics) do not collide).
2. State `pending`: CLAUDE.md and PRODUCT.md contain none of the proposed v2 markers (`Funnel Display`, `Atkinson`, `Deep Glass`, new tagline) and still contain a v1 marker (`#0D1B2A`). This is the "unchanged until sign-off" test, content-based, not a hash freeze, so unrelated edits stay legal. State `applied`: the inverse (v2 markers present; `Inter Tight`, `#277B96`, `sealed-flap brand as canonical` absent) and `git apply --check` is not required. The STATUS flip must be in the same commit as the apply.
3. Both patches are checked as a pair (a half-applied pair is the danger): test asserts STATUS is one value and both files agree with it.
4. Every hex and font name in the patches exists in `tokens.json` / `brand.json` (reuse check 3 of Q1).
5. `SIGNOFF.md` mentions both patch paths, the apply command, and `STATUS`; no machine-checkable claim in it that the test can't resolve (paths exist).

Runbook (owner, about 5 minutes, all full paths/URLs):
1. Read `https://github.com/szTheory/mailglass/blob/main/.planning/research/brand-v2-adoption/owner-signoff/SIGNOFF.md` (once the PR merges; before that, the PR's Files tab).
2. Skim the two patches at the same folder URL (`CLAUDE.md.patch`, `PRODUCT.md.patch`).
3. If it reads right, in `/Users/jon/projects/mailglass` on a branch: `git apply --check .planning/research/brand-v2-adoption/owner-signoff/CLAUDE.md.patch .planning/research/brand-v2-adoption/owner-signoff/PRODUCT.md.patch && git apply .planning/research/brand-v2-adoption/owner-signoff/CLAUDE.md.patch .planning/research/brand-v2-adoption/owner-signoff/PRODUCT.md.patch && printf 'applied\n' > .planning/research/brand-v2-adoption/owner-signoff/STATUS` (use `git apply --3way` if main moved).
4. Run `cd /Users/jon/projects/mailglass && mix test test/scripts/brand_design_md_test.exs` (must pass in `applied` state), commit as `docs(brand): adopt brand v2 in CLAUDE.md and PRODUCT.md`, open the PR.
This is one owner action (apply), not UAT; every other judgment is machine-checked. If the owner does nothing, the milestone still ships: BRDOC-03 requires "drafted", not "applied".

Strategic-fork check against the Decision Policy: adopting brand v2 was owner-approved 2026-11-13 (MILESTONE-PROPOSAL). Drafting is not a fork. Only the apply step is owner-gated, because CLAUDE.md and PRODUCT.md steer every agent session and impeccable run.

### Recommended set
A (DESIGN.md + sidecar + admin guide rewrite, hand-written with parity test), Q2 #1, Q3 patch pair + SIGNOFF.md + STATUS + test. Put the two new `design.md`-side files and the test in plans so that the test lands in the same plan as the files it pins (no window where a pinned file exists unguarded). Order: DESIGN.md and sidecar first (parity test red-then-green), config change second (it should not precede DESIGN.md: the design-system rules switch on then, and the ignore scope work needs that run), patches last.

## Adversarial pass

- **"Just make `design-system.md` at the root."** Breaks: impeccable never loads it (`designPath: null`), so the requirement is nominally met and functionally dead; and the admin guide with the same name stays stale. Rejected (C).
- **"Generate DESIGN.md from tokens."** Breaks on cost and on judgment: impeccable's Creative North Star, named rules and do's/don'ts are not in tokens.json; a generator would still need hand prose, so two sources. D-03 already rejected the same shape. Rejected (D).
- **"Link-only DESIGN.md."** Breaks the detector (no declared tokens, so `design-system-*` stays off or flags everything) and the human-skim use. Rejected (E).
- **"DESIGN.md will spam findings."** True risk: `design-system-color` already flags the unsubscribe page's v1 `#F8FBFD`, and will flag test fixtures, e2e specs, email components that legitimately inline hex (brand book "Transactional email: explicit hex equivalents"). Mitigation: scope by file with `ignores add-value design-system-color "*" --file ...` only after a recorded `impeccable detect` run shows each hit; do not pre-add a blanket ignore. A blanket `detector.designSystem.enabled:false` defeats the point.
- **"Test that CLAUDE.md is byte-unchanged."** Breaks: CLAUDE.md is edited by ordinary hygiene (release mechanics lines churn, see its generated-date footer); a hash freeze would block unrelated PRs and train people to bump it. Replaced by content-marker check plus `git apply --check`.
- **"`git apply --check` as a rot detector."** Breaks if the patch has large context in volatile regions: every CLAUDE.md edit fails an unrelated PR. Mitigated by narrow hunks (Brand & Voice block, line 27, line 140 are stable areas). Residual: a legitimate edit to those lines forces a patch refresh; acceptable, and exactly the intended fail-closed behavior. Fallback if it proves too noisy: downgrade to `--3way --check` only (still no write).
- **"Apply with `git apply`, done."** Breaks if only one patch applies (half-applied palette: CLAUDE.md says v2, PRODUCT.md says sealed-flap; every agent run then sees contradictory briefs). Mitigated: single combined command, test asserts both files agree with STATUS.
- **"Drop the `inter` ignore entirely, pass CI."** Breaks quietly: the next edit of `state.html.heex` nags forever, or worse the agent "fixes" Inter to something off-brand. The scoped ignore plus a todo is the honest state.
- **"Make the config edit part of owner sign-off."** Breaks the "owner hand-off limited to ship/brand/secrets" rule: the config is tool config, not brand identity, and leaving the v1 reason strings in place contradicts the repo on a machine-readable surface that the hook reads every edit.
- **"Put sign-off drafts in the phase directory."** Breaks at archive (path-coupled tests, memory v2.7). Rejected; use research/.
- **"Rewrite the admin guide freely."** Breaks three pinned tests (F1) and the lowercase-name lint (BRDOC-04) if "Mailglass" appears in prose; also it ships in HexDocs, so it is public text.
- **"Tagline in PRODUCT.md as 'See your email before it ships. Trace it after.'"** brand.json `toReview` flags the old tagline as read as leaky/privacy risk by test readers; the new line is the pinned one. Do not invent a variant.
- **"DESIGN.md says dark mode too."** Impeccable has one token set; double-listing dark hexes in frontmatter breaks the parity test's one-to-one map. Dark lives in the sidecar `colorMeta` and prose only.

## Footguns

1. **Generated vs committed drift**: avoided by no generator; the parity test (Q1.2) is the drift guard. The sidecar duplicates DESIGN.md narrative; test 4 binds it.
2. **CLAUDE.md read by every agent**: until `applied`, CLAUDE.md still prescribes Inter/v1 palette while DESIGN.md and brand.json say v2. During that window impeccable (reads PRODUCT.md + DESIGN.md) sees v1 brand commitments and v2 visuals. Mitigation: a first-lines banner in DESIGN.md ("Visual authority is brandbook/v2/brand.json; if PRODUCT.md or CLAUDE.md disagree about palette, type, tagline or the mark, they are pending owner sign-off: see .planning/research/brand-v2-adoption/owner-signoff/SIGNOFF.md"). A banner in DESIGN.md is not an edit of CLAUDE.md; test it exists while STATUS is `pending` and is removed when `applied`. Do NOT add banners to CLAUDE.md or PRODUCT.md (that is applying a part of the change).
3. **`hook.cache.json`** is session machine state with per-file baselines; excluded via `.git/info/exclude` only. Do not edit, do not add to the allowlist, do not commit; a CI/Hex allowlist change should not pick it up (`.impeccable/` is not in the Hex file list; the publish allowlist captures untracked files per memory, so re-check `mix mailglass.publish.check` stays clean).
4. **New test not in a required lane**: root `test/scripts/` files run only if a lane lists them (memory: 64% of admin tests ran in no lane). Register `brand_design_md_test.exs` the same way `brand_pin_test.exs` is registered, and cite the lane run in SUMMARY.
5. **Commit kind**: `CLAUDE.md`, `PRODUCT.md` and root `DESIGN.md` sit inside the core release path claim (`exclude-paths` omits them). Use `docs(...)`; a `feat(brand)` would be a phantom core release (RELH-01).
6. **Stale source-of-truth**: `brandbook/brand-book.md` and `brandbook/README.md` are v1 prose. New docs must cite `brand.json`/tokens. Recommend (outside BRDOC-03, small, reversible) a supersession banner at the top of both files plus a `docs(brand)` note; otherwise the next agent follows CLAUDE.md's "Source of truth" line into v1. Flag to the planner; do not let the design-system tests pin `brand-book.md`.
7. **Pinned substrings in the admin guide** (`token_parity_test.exs:258-266`): the sentence "brandbook/brand-book.md owns identity and voice" is asserted. Change test and doc in one commit and assert the new owner sentence.
8. **Impeccable `document` flow asks the user for North Star and voice** (Step 3). Do not run it interactively; the policy is zero human UAT. Write DESIGN.md by hand from brand.json, and use `impeccable doctor` only to validate. Never let `document` overwrite on a re-run without the "refresh/overwrite/merge" prompt: this repo's DESIGN.md will be machine-pinned.
9. **Lowercase lint scope** (BRDOC-04): DESIGN.md, the sidecar and the admin guide are in-scope prose; the capitalised module names (`Mailglass.Outbound`) are legitimate. Write the lint allowlist once (modules, `Mailglass Admin` is NOT an allowed prose form).
10. **No arrows** in new docs: the brand fonts lack U+2190-2193 (brand.json `type.license`); the glyph contract scans admin lib only, but keep DESIGN.md arrow-free for consistency, write "to".
11. **Detector first run may need the network** (launcher downloads once). It is cached here; do not wire `impeccable doctor` into CI.

## Owner questions

None that are genuinely strategic. Two things the owner only needs to know:
- The one owner action is applying the two patches (runbook above); nothing blocks the milestone if it waits.
- Open (planner-resolvable, reversible, not owner): whether the built-in unsubscribe page moves to v2 values in a later phase (recommended: file-scoped ignore now, todo, separate change).
