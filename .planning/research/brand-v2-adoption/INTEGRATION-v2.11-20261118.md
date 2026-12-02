# v2.11 Cross-Phase Integration Recheck

**Audited:** 2026-11-18  
**Scope:** Phases 179–183, 27 milestone requirements  
**Candidate:** `a295e9a950e14d7ce3ec9456f31fbda864933580`  
**Method:** Read-only source and retained-verification trace, reconciled with exact-SHA hosted run `44261984013` and the one approved local generated-doc browser attempt. No Admin preview, server, capture, or hosted rerun was started.

## Result

- **25/27 requirement paths are wired and have phase-level evidence.** BRADM-01 and BRADM-07 remain partial because current Admin browser/review evidence is missing. The generated docs output path passes on the latest exact candidate.
- **3/4 end-to-end flows are complete at source/contract level.** The Admin journey is incomplete at the current-candidate runtime/review step. The three-package docs output contract passes; Phase 183 separately retains a partial same-output browser truth because Chromium did not launch.
- **No source-level cross-phase connection was found absent.** Exact run `44261984013` failed `CI Green`, Demo Browser Evidence and Operator Browser Gate. The Demo artifact lacks `phase174/cost.json`, so no formal cost disposition exists. Diagnostic deltas were -200 seconds wall time and +7.30 runner minutes, both numerically within the approved ceilings.
- The candidate is therefore **not a passing milestone result**. Do not use the historical Admin catalog as current evidence, start the conditional Admin preview, or close the milestone.

## Phase Wiring

| Producer | Consumer | Trace | Result |
|---|---|---|---|
| Phase 179 compatibility policy and status map | Admin components, copy, and compatibility contracts | Delivery projection → `StatusMap` → `Copy` → badge/verdict components; contract tests inspect live component metadata and policy | WIRED |
| Phase 179 brand pin and trademark record | Phase 181 assets and Phase 183 publication/announcement gates | Pin manifest → shipped/Admin-served bytes; search JSON → trademark gate → announcement claim checks | WIRED |
| Phase 180 bundle generator | Admin build and required CI support-contract job | `mix` alias → asset build/check task → `AssetsCheck`; required job invokes the alias and is a `CI Green` dependency | WIRED |
| Phase 180 root theme and before-catalog | Admin shell, theme browser spec, and catalog integrity contract | cookie/system choice → root layout resolver → `<html>` theme; catalog driver → reset/seed helpers → source identity and manifest | WIRED; catalog is historical input |
| Phase 181 token roles, logo, and fonts | Admin pages and static asset serving | token source → compiled `app.css` → root shell; logo component classes → theme tokens; local font URLs → compile-time allowlist controller | WIRED |
| Phase 181 docs tokens/assets | Phase 183 README, ExDoc, and Hex checks | token parity contract and brand pin feed source README/ExDoc assets and package-byte checks | WIRED |
| Core operator projection | Phase 182 LiveView | DB delivery rows/outcome groups → search/filter → Activity/support summary and detail/timeline components | WIRED in source/contracts; current responsive journey not verified |
| Phase 182 after-catalog | independent reviewer gate | served CSS/JS hashes + restart identity → unique review inputs and verdict gate | Historically wired only; manifest is marked superseded after source changes |
| Phase 179 trademark outcome | Phase 183 launch gate | production claim scanner reads the fixed caution record; code/package readiness remains independently usable | WIRED |

No new API route, auth surface, or cross-phase service boundary was introduced in this milestone, so route-consumer and auth-protection checks do not apply. The relevant data path is the existing database projection through LiveView to rendered Admin rows and support cards; its source and focused contract links are present.

## End-to-End Flows

| Flow | Evidence of connections | Status |
|---|---|---|
| Approved identity → compatibility policy/pin → shipped tokens, logo, font, and favicon | Phase 179 pin/status/copy links; Phase 181 CSS imports, component calls, font allowlist, and source/served/pin checks | COMPLETE at source/contract level |
| Admin bundle/theme → before-catalog → tokenized Admin surface | Phase 180 build/theme/catalog contracts connect to Phase 181 compiled bundle; old catalog is explicitly historical and must not certify the current render | COMPLETE for build/theme contracts; current visual render not claimed |
| Delivery search → Needs attention/detail → truthful timeline and next step at 375px in light/dark | Core projection, LiveView components, and focused contracts connect; prior catalog/review is superseded | BLOCKED at current-candidate browser evidence (BRADM-01) |
| Brand docs/assets → ExDoc and package outputs → publish/announcement gates | README/ExDoc source setup, generated-output checks, archive allowlist, and trademark gate are connected | COMPLETE for the three-package generated-output contract; local same-output browser assertions remain unverified |

## Candidate Gate Findings

The first candidate `b5a3c48ad6c6b382585f847916c7f4c418d07cdf` failed run `44233067082`. The owner then authorized one bounded repair candidate, `a295e9a950e14d7ce3ec9456f31fbda864933580`, which completed run `44261984013` with failure. Its required outcomes were:

- `CI Green`: failed because Format Check, Mix Task Tests, Core Deterministic Suite, Credo Strict, Demo Browser Evidence and Operator Browser Gate failed.
- `Format Check`: found `test/mailglass/publish/brand_asset_allowlist_test.exs` and `test/mailglass/docs_migration_smoke_test.exs` unformatted.
- `Mix Task Tests` and `Core Deterministic Suite`: the contract fixture still writes `README.html` while the repaired checker expects lowercase `readme.html`; both report `missing_generated_readme`. Core ran 2,447 tests with one failure, 27 excluded and 7 skipped.
- `Credo Strict`: one readability finding in `test/scripts/brand_docs_contract_test.exs:90`, where the fixture CSS string contains more than three quotes.
- `Demo Browser Evidence`: all 111 Phase 174 cases passed. Phase 175 could not start Admin Playwright 1.65.1 because the container has Node 18.20.4 and Playwright requires Node 20+. Its uploaded artifact does not contain `phase174/cost.json`.
- `Docs Warnings as Errors`: all three package docs builds and the generated-output contracts passed. This resolves the earlier pinned-logo and README-output contract failure.
- `Operator Browser Gate`: 351 passed, 1 skipped, 4 failed. Three preview Axe scans timed out at 90 seconds in `browserContext.newPage`/`Target.createTarget`. The remaining Phase 177 scan used `aria-label="Mailglass sections"`, but the rendered label is `mailglass sections`.
- `Support Contract Admin` and `Support Contract Core`: passed.

The hosted run took 1,041s to failed CI Green versus the 1,241s baseline; total runner time was 107.98 minutes versus 100.68, a +7.30-minute delta. Numeric deltas were within limits, but there is no formal cost disposition because required jobs failed and `phase174/cost.json` is absent. The one follow-up candidate route is consumed; no preview or retry is authorized.

A separate approved local `scripts/verify_brand_docs.sh --browser` attempt built all packages and passed the output contract, then failed before browser assertions when macOS denied Chromium 1255's MachPortRendezvous bootstrap (error 1100). No browser was installed and no retry was made. The Phase 183 same-output browser truth remains partial. Neither this docs check nor the hosted run establishes a current responsive Admin journey or reviewer verdict. Detailed findings are in [182-07-CHECK.md](../../phases/182-admin-words-and-layout-one-job-first/182-07-CHECK.md) and [the exact candidate report](admin-current-evidence/current-a295e9a-20261118T074427Z/hosted-run-report.md).

## Requirements Integration Map

`WIRED` means the relevant producer-to-consumer connection is traced and has evidence in the phase verification. `PARTIAL` means source connections exist but the requirement’s current end-to-end evidence is missing. No requirement is orphaned.

| Requirement | Integration path | Status | Issue |
|---|---|---|---|
| BRPOL-01 | Compatibility policy → source verifier and API stability docs | WIRED | — |
| BRPOL-02 | Delivery projection → `StatusMap` → displayed status classes | WIRED | — |
| BRPOL-03 | `Components` → `Copy` → `StatusMap` keys/classes | WIRED | — |
| BRPOL-04 | Approved archive digest → pin manifest → shipped/Admin-served asset bytes | WIRED | — |
| BRPOL-05 | Search record → trademark gate → announcement/claim decision | WIRED | — |
| BRPIPE-01 | Admin asset generator → check task → support-contract CI job | WIRED | Candidate `CI Green` failed; route not accepted |
| BRPIPE-02 | Cookie/system theme → root layout `<html>` → themed surface/browser contract | WIRED | — |
| BRPIPE-03 | Demo reset/seed → current-source identity → before-catalog manifest | WIRED | Catalog is historical by design |
| BRTOK-01 | Role map/tokens → compiled bundle → Admin theme slots | WIRED | — |
| BRTOK-02 | Declared foreground/background roles → contrast contract | WIRED | — |
| BRTOK-03 | Bundled font bytes → allowlisted local route → CSS font URLs | WIRED | — |
| BRTOK-04 | Pinned logo/favicon assets → components/root layout | WIRED | — |
| BRTOK-05 | Accessibility/brand tests → axe baseline ratchet | WIRED | Candidate Operator browser job failed; not a current passing run |
| BRTOK-06 | Protected email defaults → core regression contract | WIRED | Candidate Core Deterministic Suite failed |
| BRADM-01 | Delivery query → LiveView search/detail → 375px light/dark journey | PARTIAL | Current candidate journey is absent; no browser preview was allowed |
| BRADM-02 | Localized timestamps/status map → rendered timestamp and pane mark | WIRED | — |
| BRADM-03 | Delivery LiveView → Activity label with unchanged route | WIRED | — |
| BRADM-04 | Shared rendered copy → Admin/Account vocabulary with public identifiers retained | WIRED | — |
| BRADM-05 | Support summary → orphan count and accessible mailer name | WIRED | — |
| BRADM-06 | Loaded history/reason → cause sentence or honest fallback | WIRED | — |
| BRADM-07 | Current served asset identity → independent review gate and unique evidence | PARTIAL | Existing review is explicitly superseded; no current served SHA/reviewer evidence |
| BRDOC-01 | README headers → immutable pinned light/dark lockups | WIRED | Exact candidate docs builds passed; live host pages remain unobserved |
| BRDOC-02 | Three package configs → ExDoc assets/build/output checks | WIRED | Exact candidate run passed all three generated-output contracts; Phase183 retains a separate local browser truth |
| BRDOC-03 | Token contract → design-system docs and owner-review drafts | WIRED | Draft sign-off is still an owner decision, not a missing source link |
| BRDOC-04 | Name lint and Hex allowlist → package readiness checks | WIRED | Candidate Format Check failed |
| BRDOC-05 | Favicon catalog → accepted historical producer provenance validator | WIRED | No new browser/capture claim; recapture stop remains in force |
| BRDOC-06 | Trademark record → announcement claim gate, separate from code rollout | WIRED | — |

### Requirements with no cross-phase wiring

These acceptance criteria are intentionally self-contained and have no separate cross-phase runtime consumer: **BRTOK-02** (static contrast check) and **BRTOK-06** (protected email defaults). Their lack of a cross-phase API is not an orphan or a broken connection.

## Phase 184 Closure Route Update — 2026-11-18

The one approved closure route stopped at its first local docs-build preflight: macOS `sandbox-exec` returned `sandbox_apply: Operation not permitted` (exit 71) before Mix ran. No source repair, docs/browser assertion, diagnostic cell, candidate push, workflow dispatch, preview, or reviewer was started. The owner dependency/module/browser roots and protected Phase 182-07, catalog, favicon, seed, and capture inventories were hash-checked and unchanged. BRADM-01, BRADM-07, and BRDOC-02 remain open; the route is not retried under this plan. See [retained Phase 184 evidence](../../phases/184-close-admin-and-docs-browser-evidence-gaps/184-01-CHECK.md).

## Next Step

Keep v2.11 at `gaps_found`. The one owner-authorized repair candidate and dispatch were consumed and failed; no preview is eligible. Plan 182-07 prohibits a third candidate, retry, rerun or preview. New implementation and hosted work requires a fresh owner-approved scope. That scope should include cheap preflights for whole-checkout formatting, the README fixture path, Credo fixture readability, Demo Node version and the exact Phase 177 selector; the preview Axe page-creation failures need diagnosis without retries. Preserve the 5-minute wall / 10-minute runner limits with no overage. The local Phase 183 browser issue also needs an authorized path that does not install a replacement browser. Do not rerun favicon capture or its alias.
