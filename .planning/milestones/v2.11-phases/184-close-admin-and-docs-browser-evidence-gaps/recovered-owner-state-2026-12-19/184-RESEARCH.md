# Phase 184: Close Admin and docs browser evidence gaps - Research

**Researched:** 2026-11-18
**Candidate base:** `a295e9a950e14d7ce3ec9456f31fbda864933580`
**Scope:** Original 184-01 route plus the owner-authorized 184-02 recovery addendum below.

## Findings

### Candidate CI failures

- The whole-repository formatter job found two pre-existing unformatted test files: `test/mailglass/publish/brand_asset_allowlist_test.exs` and `test/mailglass/docs_migration_smoke_test.exs`. Run the whole-checkout format check before lengthy suites and format only those files if needed.
- `test/scripts/brand_docs_contract_test.exs` creates `README.html`, while `scripts/brand_docs_check.exs` currently checks `readme.html`. The browser contract `mailglass_admin/e2e/docs-theme-contract.cjs` checks `README.html`; retained Phase 183 reports say package output contracts passed. Resolve the case from the exact generated output before changing the checker/fixture, and make every contract agree with that observed path.
- The docs fixture's inline CSS string triggers Credo's quote-count readability rule. Use a delimiter-appropriate raw sigil or equivalent that preserves the fixture's CSS bytes exactly.
- The Phase 177 browser spec's expected navigation name differs only in case from the rendered accessible name (`Mailglass sections` vs `mailglass sections`). Update the assertion to the observed accessible name and wait for the LiveView page content to be visible before asserting it; do not introduce a vacuous selector fallback.

### Playwright runtime

`reference/demo_app/Dockerfile` installs Debian's Node 18 runtime. The evidence runner executes the Demo Playwright 1.60 suite and then the Admin Playwright 1.65.1 suite inside the same `demo_e2e` container. The Admin lockfile declares Node `>=20`, while Playwright's official v1.65 release notes say Node 20 is no longer tested and recommend Node 22, 24, or 26. Select Node 22. Keep Phase 174 on its existing Node 18 / Playwright 1.60 path and scope Node 22 to the Admin 1.65.1 commands. The CI workflow already uses a commit-pinned `actions/setup-node` Node 22 step in other jobs; carrying its tool-cache runtime into the existing Demo job/container avoids a project dependency or replacement browser image. Add an explicit major-version preflight before the Admin `npm ci` and record the active Node version with existing evidence.

Primary source: [Playwright v1.65 release notes](https://playwright.dev/docs/release-notes) and [Playwright installation requirements](https://playwright.dev/docs/intro).

### Browser failure diagnosis

- Phase 177 browser coverage is in `mailglass_admin/e2e/phase177-account.spec.js`; the server-side nav test already uses the rendered lowercase accessible name.
- Preview Axe cells already run with zero retries. The reported `Target.createTarget` failure occurs at page creation before the assertions execute. Run one focused preview/theme cell in the existing pinned Playwright Docker path, one worker, zero retries, and the current timeout. Preserve the Axe tags, baseline equality and selectors. Capture enough browser/runner logs to classify a server readiness, browser process, or CDP target failure.
- Do not rerun the full operator suite merely to diagnose the target-creation seam. The repository's `scripts/gsd-regression-gate.sh` already has a pinned-image, resource-bounded, zero-retry browser path with a readiness relay.

### Docs browser on generated output

`scripts/verify_brand_docs.sh` owns one temporary output root, builds all three package docs there, checks the generated outputs, and passes that exact root to `docs-theme-contract.cjs`. The current browser command runs on the host; the browser contract accepts `--all --output-root`. Reuse the already available Playwright 1.65.1 image and keep the output root alive through the browser check. The container should see the checkout and output root read-only, run with bounded resources and no network, and fail closed if the exact image is absent; do not pull an image, install a browser, or fall back to stale checkout docs. Ensure `git show` can read the pinned source commit in the container, or provide the verified pinned blobs without changing their identity.

### Route and cost guard

- Before the single `workflow_dispatch`, complete cheap formatting, fixture/Credo, Node 22 runtime, selector/readiness, docs-browser image, and bounded Axe preflights.
- Keep the hosted run on the exact pushed candidate SHA and the existing CI workflow. Verify the Demo artifact contains `phase174/cost.json`, `phase175` evidence and source identity; verify expected/executed counts match; compare against the approved same-profile baseline. Both measured deltas must be within +5 minutes wall and +10 minutes runner. Failed checks, missing artifacts/receipt, count mismatch or over-budget results stop before preview.
- The previous candidate used +7.30 runner minutes of the +10-minute allowance, leaving 2.70 minutes of headroom. The Admin Node fix should reuse the already pinned Node 22 setup action and mounted tool cache; avoid a second large browser image pull or another Playwright install path.
- Only after hosted and cost gates pass is the one isolated candidate-owned Admin preview and independent review authorized. Preserve the old Phase 182-07 stop, owner worktree, and favicon source/capture stop.

## Recommended implementation shape

1. Repair formatting and deterministic docs fixture/Credo issues, resolving README filename casing against an actual temporary package build.
2. Add a Node 22 runtime preflight and provide Node 22 only to the Admin Playwright 1.65.1 leg inside the existing cost-recording evidence container; keep the Demo Playwright 1.60 leg on Node 18.
3. Fix the Phase 177 accessible-name selector/readiness assertion. Diagnose one preview Axe target-creation case with the existing Docker browser runner, unchanged timeout/assertions and zero retries.
4. Extend the docs verification script to run the browser contract in the already installed Playwright image against the exact generated output root, then clean the owned output.
5. Run only one exact-SHA hosted dispatch after local preflight. Enforce all CI, count, cost and resource gates before any preview.

## Original plan 184-01 boundary

Plan 184-01 allowed one candidate route and is now blocked before Mix. It did not authorize an alternate boundary or retry. No npm/browser/image installation, image pull, favicon recapture, new product behavior, merge, release, deploy, tag, archive, or owner-worktree cleanup was authorized by that plan.

## Recovery addendum for plan 184-02 — 2026-11-18

### Evidence verifier and baselines

- The retained 184-01 directory contains only source identity plus the docs-build log, PID, and exit receipts. Those three receipt hashes recheck, but the per-path owner/protected manifests and `184-01-route.cjs` helper do not exist. Do not claim a full 184-01 `verify-all` pass or reconstruct missing preimages from aggregate hashes.
- Before any Mix/source/browser action, create a Node-built-in-only route helper with deterministic `node:test` fixtures. It must verify a complete retained route manifest and authenticated candidate source; its verify modes must be read-only and fail closed on missing/tampered inputs, ambiguous attempt markers, or absent cleanup receipts.
- Capture sorted path/type/mode/symlink-target/content-hash manifests for owner WIP, dependencies/modules/browser roots, catalogs, favicon inputs, seeds, protected Phase 182-07 files, and all allowed report targets. Keep owner file contents and secrets out of evidence; retain only the path metadata and hashes necessary for deterministic comparison. Record report-target preimages separately. Capture source commit/tree identity and an authenticated source bundle or equivalent before candidate cleanup.

### Candidate-owned dependency snapshot

- The four owner dependency trees total approximately 133 MiB / 9,260 files, reside on the same APFS data volume as `/private/tmp`, and the read-only inventory found no symlinks or multiply linked files. About 309 GiB was free during this read-only check. No snapshot was created or tested.
- The host has the required Elixir `1.18.4-otp-27` / Erlang OTP `27.3.4.13` runtime when explicitly selected. The exact pinned Elixir/OTP Docker image is absent locally; the standard toolchain Compose target uses shared resources and is unsuitable as-is.
- A candidate-owned `cp -c` snapshot of each dependency tree is plausible and may fall back to a regular copy. It is not proven until the plan's disposable clone preflight and hash/path checks pass. Never use hard links or symlinks into owner caches. Before Mix, compare lockfiles, full inventories, modes and hashes; enforce candidate dependency snapshots read-only and write all build output under candidate-owned `_build` paths. No `mix deps.get`, package install, image build/pull, permission escalation, or fallback to shared owner deps. Any boundary failure stops before Mix and source repair.

### Hosted and preview gates

- CI policy classifies Demo Browser Evidence and Operator Browser Gate as advisory relative to the `CI Green` aggregate. Plan 184-02 must require those two lanes separately as phase gates rather than describe them as constituents of `CI Green`.
- Freeze the Operator inventory at 356 cases across 19 files: 355 pass, one named guarded skip, zero failed/flaky. Demo expects 169 cases in each cold and warm condition: 111 demo + 6 hooks + 26 fidelity + 26 Axe. Do not reuse the obsolete 310-pass Operator count.
- Require the `phase178-cost-disposition.v1` receipt bound to the full SHA and hashes of its seven inputs (baseline run/jobs, dispatch run/jobs, Operator log, Demo cost, and candidate `expected.json`). Baseline run: `40414024714`; absolute limits: 1,541 seconds wall time and 110.68333333333334 runner minutes. Both budget flags must pass; count-mismatch flags must be false. Missing/failed jobs, mismatched counts, missing receipt, or overage stops before preview.
- A preview remains conditional on the one exact-SHA push/dispatch and all separate phase gates plus the formal cost receipt. Preserve zero retries, unchanged +5/+10 ceilings, one isolated preview, two independent reviews, owner-demo resources, favicon stop, and Phase 182-07 stop.

## Updated recommended implementation order

1. Build and fixture-test the verifier; retain complete owner/protected/report-target baselines and authenticated candidate source before any effect.
2. Prove a disposable candidate-owned dependency snapshot is independent, hash-equal, read-only and within candidate roots; confirm explicit runtime and candidate build paths. Stop before Mix if any check fails.
3. Repair only the identified candidate seams, run cheap formatter/fixture/Credo/runtime/count preflights first, then one zero-retry docs/browser diagnostic route.
4. Push one exact candidate and dispatch once. Require CI Green plus the separate Demo and Operator gates, exact counts, formal cost receipt and existing timing ceilings.
5. Run one isolated preview and two independent reviews only after all gates pass; clean only task-owned resources and verify retained evidence without rerunning tests or CI.

## Plan 184-04 route-specific review — 2026-11-18

The owner authorized one fresh Phase 184 plan and candidate route, raising the cap to 28. The exact base commit is present at remote branch `gsd/v2.11-phase182-admin-evidence`: SHA `a295e9a950e14d7ce3ec9456f31fbda864933580`, tree `55274beccd045fff361aead1732b14e5e00d587f`. The owner `main` Git object database lacks that commit and contains broad unstaged work; fetch and build only in a standalone task-owned checkout. The live remote branch is a provenance source, not a mutable base selector: require exact SHA/tree and a direct-child repair commit.

The 184-03 retained verifier is valid for its synthetic post-removal regression but is not sufficient to authorize live 184-04 effects. It is bound to 184-02 identity/report paths, does not recompute the protected-tree manifest, permits insufficiently authenticated push/dispatch/preview stage transitions, accepts self-asserted hosted artifact/cost summaries without proving ZIP-member bytes, does not fully bind independent review outputs, and can accept an empty cleanup inventory. Build a fresh route-specific verifier and offline fixtures before any candidate source edit or Mix/browser/hosted action. At minimum, replay owner/index/status and complete protected inventories; exact one-to-one dependency snapshot mapping, path/mode/hash/inode and write-denial proofs; immutable candidate SHA/tree/branch/ref provenance; exact effect argv and exclusive attempt markers; complete repository/workflow/run/attempt/job bindings; archived Demo artifact member and seven-input formal cost recomputation; same-output docs build/browser manifests; served CSS/JS identity, ReviewGate raw verdict/calibration/quote proof; and cleanup ownership even when owner drift occurs. Keep raw PII-bearing inventories private or hash-only in retained public evidence.

Route constraints remain one push, one dispatch, and one conditional loopback-only preview with two independent reviews. Separate `CI Green` from the Demo and Operator policy gates; freeze the current Operator count (356 cases, 355 passed and one named guarded skip) and Demo cold/warm counts (169 each). Pin baseline run `40414024714`; preserve the unrounded +5-minute wall and +10-runner ceilings. No retry, rerun, image/package install, image pull, new PR while the one-open-PR limit is occupied, merge, release, deployment, publication, main push, archive, or tag. If any required proof is absent or ambiguous, stop later effects and still run exact cleanup.

The open release-please PR is #325, so this route must not create or modify a PR. Existing Phase 182-07, Phase 184-01/02, and favicon stops remain unchanged. No additional plan or route is authorized after 184-04.

---

*Phase: 184-Close Admin and docs browser evidence gaps*
*Research base: a295e9a950e14d7ce3ec9456f31fbda864933580*

## Phase 184-06 recovery addendum — 2026-11-19

The live remote `main` is `b0b9cf0dd65aa3547b746fc0134e77e1777dd4e2` (tree `65a…`), while PR #325 remains open against `c94fcdda32c73c93628b840f0b6b9feafe43cb17`. The phase source `a295e9a950e14d7ce3ec9456f31fbda864933580` (tree `55274beccd045fff361aead1732b14e5e00d587f`) is a separate descendant of `c94fcdd` with 299 commits absent from current `main`; lock-refresh commit `32dba23e97afe964e6e763c35288df69b71f223e` is its ancestor, and the four later commits do not change lockfiles. [VERIFIED: GitHub refs and compare API](https://github.com/szTheory/mailglass/compare/32dba23e97afe964e6e763c35288df69b71f223e...a295e9a950e14d7ce3ec9456f31fbda864933580), [PR #325](https://github.com/szTheory/mailglass/pull/325)

The official [Plug advisory](https://github.com/elixir-plug/plug/security/advisories/GHSA-qj4r-jh2r-rw3f) lists versions before 1.20.4 as affected and Plug 1.20.4 as fixed. Run 44437512978 showed `mix deps.get --check-locked` proposing Plug 1.20.4 together with major `idna` 8.0.0, while Hex Audit reported Plug 1.20.3; the official [Mix docs](https://mix.hexdocs.pm/1.18.1/Mix.Tasks.Deps.Get.html) define `--check-locked` as raising when lockfile changes are pending.

The reviewed patch updates five lockfiles: `mix.lock`, `mailglass_admin/mix.lock`, `mailglass_inbound/mix.lock`, `reference/demo_app/mix.lock`, and `reference/host_app/mix.lock`. The candidate locks have Plug 1.20.4 and telemetry 1.4.3 in all five, Bandit 1.15.0 in the Demo lock, and plug_crypto 2.2.1 in the Host lock. Root Swoosh 1.29.3 metadata includes `{:idna, ">= 6.0.0 and < 8.0.0", [hex: :idna, repo: "hexpm", optional: false]}` [VERIFIED: `mix.lock:63`], so keep idna below 8. The lock-refresh commit is already an ancestor of `a295`; its changes are present there. [VERIFIED: GitHub commit patch](https://github.com/szTheory/mailglass/commit/32dba23e97afe964e6e763c35288df69b71f223e)

**Planning recommendation:** use the reauthenticated exact `a295` source base with only narrowly scoped, already approved 184-05 source fixes; do not plan from current `main` alone or use owner WIP. Cheaply recheck current refs, the five lockfiles, and the advisory state before effects. Keep candidate-owned read-only dependency snapshots and candidate-owned build outputs; preserve the single push/dispatch/conditional-preview route, no-retry rule, open-PR restriction, +5-minute wall / +10-runner-minute ceilings, and every existing cleanup and stop gate. If refs drift, the lock delta requires idna 8, or any preflight is ambiguous, stop before allocation. [VERIFIED: Phase 184 D-15/D-21 and 184-05-PLAN]

The dependency advisory is a multipart parser memory-exhaustion issue. This recovery does not change application code outside the approved 184-05 fixes. [CITED: EEF CNA](https://cna.erlef.org/cves/CVE-2026-120287.html)

## Phase 184-09 compatibility addendum — 2026-11-19 (D-28)

This addendum is for the final owner-authorized plan only. It supersedes the earlier 184-06 recommendation to keep `idna` below 8 because that recommendation was based on Swoosh 1.29.3/1.26.2 constraints; it does not reopen any old route or relax any other stop.

**D-28 (scope copied verbatim from `184-CONTEXT.md`):** “On 2026-11-19 the owner authorizes exactly one additional Phase 184 gap-closure plan, `184-09`, raising the v2.11 cap from 32 to 33, and one fresh bounded exact-candidate route. Start from the sealed a295 source/tree and the hash-verified selected patch recorded by 184-08, but use a new route namespace, controller/evidence, branch, and counters. Diagnose and fix the read-only `earmark_parser` Leex build seam in a candidate-owned writable build view; do not alter canonical dependency snapshots. Refresh only existing locked dependencies required to resolve the current lock/security gate, with focused idna/Swoosh compatibility evidence; add no package or unrelated upgrade. The route may make at most one no-PII candidate push and one exact-SHA hosted dispatch. A loopback-only preview and independent reviews remain conditional on every existing job, browser, artifact/count, privacy, and formal cost gate passing. Preserve zero retries/reruns, +5-minute wall / +10-runner limits, #325 unchanged, Phase 182-07 and favicon capture stops, owner WIP and demo services, and all prohibitions on PR mutation, merge, release, deployment, publication, tag, and archive. No existing route, receipt, snapshot, or failure allowance is reopened. Any missing, incompatible, ambiguous, failing, or over-budget prerequisite blocks later effects and is terminal for this route.”

### Advisory and smallest compatible lock update

The EEF CNA advisory for CVE-2026-117678 says `idna` releases from 0.5.0 through versions before 8.0.0 are affected. The vulnerable path decodes attacker-controlled overlong `xn--` labels before enforcing DNS's 63-octet label limit. The published fix is `idna` 8.0.0. [CITED: EEF CNA advisory](https://cna.erlef.org/cves/CVE-2026-117678.html) The Hex release API records `idna` 8.0.0 as published 2026-11-12 with no package requirements. [VERIFIED: Hex release API](https://hex.pm/api/packages/idna/releases/8.0.0)

`idna` cannot be bumped alone in the current graph: the five sealed `a295` locks all pin 7.1.0, and each locked Swoosh version requires `idna < 8.0.0`. The exact source rows are:

| Lockfile | Current locked entries at `a295` |
|---|---|
| `mix.lock` | `"idna": {:hex, :idna, "7.1.0", ...}` at line 26; `"swoosh": {:hex, :swoosh, "1.29.3", ... {:idna, ">= 6.0.0 and < 8.0.0", ...}}` at line 63 |
| `mailglass_admin/mix.lock` | `idna` 7.1.0 at line 23; Swoosh 1.29.3 with the same `< 8.0.0` constraint at line 50 |
| `mailglass_inbound/mix.lock` | `idna` 7.1.0 at line 19; Swoosh 1.29.3 with the same `< 8.0.0` constraint at line 45 |
| `reference/demo_app/mix.lock` | `idna` 7.1.0 at line 18; Swoosh 1.29.3 with the same `< 8.0.0` constraint at line 54 |
| `reference/host_app/mix.lock` | `idna` 7.1.0 at line 17; Swoosh 1.26.2 with the same `< 8.0.0` constraint at line 44 |

These values were read directly from the sealed `a295e9a950e14d7ce3ec9456f31fbda864933580` Git objects. [VERIFIED: `mix.lock:26,63`; `mailglass_admin/mix.lock:23,50`; `mailglass_inbound/mix.lock:19,45`; `reference/demo_app/mix.lock:18,54`; `reference/host_app/mix.lock:17,44`]

The smallest compatible existing-package set is **Swoosh 1.30.0 plus `idna` 8.0.0**, updated in all five lockfiles. Hex metadata shows Swoosh 1.30.0 was published 2026-11-18 and changes its `idna` requirement to `>= 6.0.0 and < 9.0.0`; comparison with 1.29.3 metadata shows its other declared package requirements are unchanged. [VERIFIED: [Swoosh 1.30.0 Hex metadata](https://hex.pm/api/packages/swoosh/releases/1.30.0), [Swoosh 1.29.3 Hex metadata](https://hex.pm/api/packages/swoosh/releases/1.29.3)] The upstream 1.30.0 changelog explicitly records “Allow IDNA 8.x”. [CITED: [Swoosh v1.30.0 changelog](https://github.com/swoosh/swoosh/blob/v1.30.0/CHANGELOG.md)] The root project already declares the broad existing requirement `{:swoosh, "~> 1.25"},` (`mix.exs:164`); Elixir's version-requirement guidance says `~> 1.2` admits later 1.x minors while excluding 2.x. [VERIFIED: `a295:mix.exs:164`; CITED: [Elixir dependency version guidance](https://elixir.hexdocs.pm/main/library-guidelines.html#dependency-version-requirements)] Therefore no direct `idna` dependency or `mix.exs` constraint change is needed. Keep the update limited to the current graph. If the single resolver pass needs any additional package changes, inspect and justify each before accepting it; if the graph cannot resolve with the narrow set, stop rather than widen to unrelated upgrades.

### Compatibility behavior to cover

`idna` 8 is a major release with intentional validation changes. Its changelog says it now rejects malformed Punycode/A-labels, empty interior labels, overlong DNS names by default, invalid UTF-8 inputs, and some mixed-direction names that were previously accepted; it also updates Unicode data to 18.0, fixes prior ZWNJ rejection, and makes normalization independent of the OTP release. [CITED: [idna 8.0.0 changelog](https://idna.hexdocs.pm/changelog.html)] These are observable behavior changes and should be treated as compatibility cases rather than assuming a lock-only change is behavior-neutral.

Swoosh 1.30.0's renderer invokes `:idna.utf8_to_ascii/1` on the domain portion while preserving the local part; upstream tests cover Unicode-domain conversion, recipient lists, and a trailing root dot. [CITED: [Swoosh renderer at v1.30.0](https://github.com/swoosh/swoosh/blob/v1.30.0/lib/swoosh/email/render.ex), [renderer tests](https://github.com/swoosh/swoosh/blob/v1.30.0/test/swoosh/email/render_test.exs)] Mailglass's adapter passes the `%Swoosh.Email{}` through to the configured Swoosh adapter; the in-repo source quote is `def deliver(%Mailglass.Message{swoosh_email: %Swoosh.Email{} = email} = msg, opts) do` (`lib/mailglass/adapters/swoosh.ex:52`). [VERIFIED: `a295:lib/mailglass/adapters/swoosh.ex:52-56`] A bounded compatibility check should prove that the Mailglass/Swoosh outbound path still renders an ASCII address unchanged, converts a valid IDN such as `reader@bücher.example` to `reader@xn--bcher-kva.example` without changing the local part, and preserves a trailing root dot. Where negative cases are covered, test malformed A-label / invalid UTF-8 / DNS-length rejection only against the updated candidate; do not run the advisory's multi-kilobyte timing proof against the old 7.1.0 snapshot. The dependency's upstream test currently uses the internal `Swoosh.Email.Render` module (`@moduledoc false`), so prefer exercising one existing outbound serialization/adapter path or isolate any direct renderer assertion as a deliberate dependency-integration test rather than treating that module as Mailglass's public API.

A sealed-source grep over `.ex` and `.exs` files found no direct `:idna`/`Idna` call in Mailglass. Treat that as a search observation, not proof that no transitive behavior is reachable: Swoosh's renderer is the relevant integration seam. Existing Mailglass compatibility coverage includes the `verify.provider_compatibility` alias in `mix.exs`; its targeted test list should remain the cheap app-level check after version and lock validation. [VERIFIED: `a295:mix.exs:332`]

### Leex build boundary and efficient preflight

The 184-08 failure is explained by the build boundary: Mix's Leex compiler writes generated `.erl` files beside the `.xrl` source, and the canonical `earmark_parser` dependency snapshot is intentionally read-only. [CITED: [Mix `compile.leex` documentation](https://mix.hexdocs.pm/Mix.Tasks.Compile.Leex.html)] OTP's Leex API has a `scannerfile` option, but adapting dependency compilation around a custom output path adds another compiler seam. [CITED: [OTP Leex `file/2` documentation](https://www.erlang.org/doc/apps/parsetools/leex.html)] Prefer a disposable, candidate-owned writable copy of only the verified `earmark_parser` package in the route's writable dependency/build view. Keep the canonical snapshot read-only; verify its complete file/mode/hash inventory before and after compilation, and ensure every generated `.erl`/`.beam` and Mix manifest remains inside the disposable route. Remove only that route-owned copy during its terminal cleanup. This is a small, explicit writable boundary and does not add a dependency or weaken the source snapshot.

Recommended order for 184-09:

1. Hash-check the retained patch, sealed source/tree, and five lock inputs; use a new route namespace and zeroed effect counters.
2. Run the one authorized existing-dependency resolution for Swoosh/idna in candidate-owned paths. Inspect the graph before materializing packages; require Swoosh 1.30.0 and idna 8.0.0 in all five lockfiles, no package additions, and no unexplained lock deltas. Run `mix deps.get --check-locked` and the security audit only after the lockfiles agree.
3. Run cheap static gates first: whole-candidate `mix format --check-formatted`, focused lock/tree checks, the DB-free docs fixtures and Credo, then candidate-owned `earmark_parser` compilation and its snapshot-integrity checks. The 184-08 whole-checkout formatter found two files outside its selected patch (`test/mailglass/docs_migration_smoke_test.exs` and `test/mailglass/publish/brand_asset_allowlist_test.exs`); if still unformatted, include only the necessary formatting corrections in the isolated candidate and do not modify owner WIP.
4. Run the focused Swoosh/provider compatibility checks and docs same-output browser preflight before the one hosted dispatch. Keep the route's zero-retry, one-push/one-dispatch, existing browser/count/artifact/privacy/cost gates, and conditional loopback preview unchanged. No CI rerun is justified just to diagnose prior timing.

One integration finding remains separate from the local acceptance path: the required docs CI job at the sealed candidate invokes `bash scripts/verify_brand_docs.sh` without `--browser`. The one same-output browser receipt can establish the browser criterion for the exact candidate; adding a browser install/image setup to CI is a distinct design implication and must not be added casually, because the current local route forbids extra installs and image pulls. The plan should keep the hosted workflow within existing runner/browser contracts and record exactly which same-output evidence the single route establishes. [VERIFIED: `a295:.github/workflows/ci.yml:789-790`; `a295:scripts/verify_brand_docs.sh:8-22`]

### Source record

- [EEF CNA: CVE-2026-117678](https://cna.erlef.org/cves/CVE-2026-117678.html)
- [Hex API: idna 8.0.0](https://hex.pm/api/packages/idna/releases/8.0.0)
- [Hex API: Swoosh 1.29.3](https://hex.pm/api/packages/swoosh/releases/1.29.3) and [Swoosh 1.30.0](https://hex.pm/api/packages/swoosh/releases/1.30.0)
- [Swoosh 1.30.0 changelog](https://github.com/swoosh/swoosh/blob/v1.30.0/CHANGELOG.md), [renderer](https://github.com/swoosh/swoosh/blob/v1.30.0/lib/swoosh/email/render.ex), and [renderer tests](https://github.com/swoosh/swoosh/blob/v1.30.0/test/swoosh/email/render_test.exs)
- [idna 8.0.0 changelog](https://idna.hexdocs.pm/changelog.html)
- [Mix `compile.leex`](https://mix.hexdocs.pm/Mix.Tasks.Compile.Leex.html) and [OTP Leex](https://www.erlang.org/doc/apps/parsetools/leex.html)
