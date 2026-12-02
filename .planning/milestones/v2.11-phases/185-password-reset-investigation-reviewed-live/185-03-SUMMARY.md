---
phase: 185-password-reset-investigation-reviewed-live
plan: 03
status: complete
subsystem: ui
requires:
  - phase: 185-password-reset-investigation-reviewed-live
    provides: plan 185-02 owner review, detail order and push approval
provides:
  - Full detail leads with the verdict (D-15), pinned by the journey test
  - Draft pull request https://github.com/szTheory/mailglass/pull/337
affects: [185-03 Task 2, 185-03 Task 3]

actuals:
  tokens: 1483 # chars/4 over git diff 359fe573..812a14ee
  tasks: 0 # Task 1 is not done until CI Green passes
  commits: 5
plan_head_before: 359fe57316a56ce0ad871d192b88f6da9f531a9f
plan_head_after: 812a14ee90b7d5b99b4b62f9bd772ac991085436
commits: 5

requirements-completed: [BRADM-01, BRADM-07] # closed by the merge of #337 as 2d2ade4c
merge_commit: 2d2ade4c69728faa05a3666a428647c9a696a183
completed: 2026-12-02
---

# Phase 185 Plan 03 summary

## Outcome (final, 2026-12-02)

Plan 185-03 is complete. Pull request [#337](https://github.com/szTheory/mailglass/pull/337) (`feat(admin): show why an email failed and put the verdict first`) was squash-merged to `main` as `2d2ade4c69728faa05a3666a428647c9a696a183`. The merged tree passed CI Green, Operator Browser Gate and Demo Browser Evidence on its last head `72e24bbc`. BRADM-01 and BRADM-07 are closed; [#338](https://github.com/szTheory/mailglass/pull/338) (`94b9e057`) closed the remaining v2.11 requirements. The owner-approved one-time judge cap exception (item `deliveries__northstar__reset-search__1440__light`) is recorded in `185-UAT.md`. Deferred items 1 to 8 are in `deferred-items.md` and the milestone audit.

The sections below are the execution record written while the plan ran. Where they say Task 1 or CI is open, that was true at the time and is superseded by this section and by "Task 2 resumed".

## State

- Task 1: fix pass committed and pushed (push (a)); draft pull request open. CI result below.
- Local HEAD and pull request head: `812a14ee90b7d5b99b4b62f9bd772ac991085436`. `origin/main` was `224903c0` (not moved).
- Pull request: https://github.com/szTheory/mailglass/pull/337 (draft, `fix(admin): show why an email failed and put the verdict first`).
- Tasks 2 and 3: not started. No Compose project or directory was created by this plan so far.

## Task 1

### Detail order (verdict-first)

- Red before the move: `phase182_journey_test.exs`, 58 tests, 1 failure ("the verdict must come before \">Subject<\" in the detail header").
- Green after the move: 58 tests, 0 failures.
- Neither component call changed. No heading level changed; the heading order is logged in `deferred-items.md` item 6.
- The Storybook flow and area stories draw the production components, so no story or story test needed a change. The owner's Storybook server (port 4035, not restarted) already served the new order.
- No new class; the bundle matches a fresh build (138578 bytes) and no superseded marker changed.

### Commits

| commit | subject |
|---|---|
| `76fa24db` | fix(admin): lead Full detail with the verdict, before the subject and recipient |
| `af92d444` | test(admin): require the verdict before the subject and recipient on Full detail |
| `3702aae3` | test(admin): hold the stat card gate to the screens that draw stat cards |
| `30d20f53` | fix(admin): stop the deliveries list docs linking a hidden function |
| `812a14ee` | chore: remove the design detector exception for the Storybook fidelity spec |

### Owner comments

All 19 rows already fixed; the commit column in `185-UAT.md` now names real commits. Row 13 reads fixed through row 15; row 11's open point is closed by row 14. Row 17 keeps one deferred leftover (`deferred-items.md` item 5). Nothing was redone or restyled.

## Deviations from the plan

All three were breaks of required CI lanes caused by this branch, found by running the lanes locally before the push (Rule 3).

1. Design System Conformance: `STATCARD-GATE` required `Components.stat_card` in `operator_live.ex`, which comment 10 removed. The gate no longer requires it there; the inbound requirement and both bans stay. Checked with planted violations (raw card shape, private `stat` helper, inbound without the component: each exit 1; clean copy: exit 0). `3702aae3`.
2. Docs Warnings as Errors: the `DeliveriesList` module doc linked a hidden function (from `e6c71850`). Wording only. `30d20f53`.
3. Mix Task Tests (lane contract): `e2c9a757` added a design detector exception, and `test/scripts/brand_design_md_test.exs` requires none. Removed; `.impeccable/config.json` equals main again. The local design detector may flag the deliberate Georgia fixture in `storybook-fidelity.spec.js` again. `812a14ee`.

## Blocker: package allowlist (owner permission needed)

- `mix mailglass.publish.check --allowlist-only` (in Mix Task Tests, which CI Green needs) fails: `lib/mailglass_admin/operator/verdict_evidence.ex` (added by `34ef00b1`) is not in `.planning/publish/mailglass_admin-files.expected`.
- Fix: add that one line after `lib/mailglass_admin/operator/timeline.ex` and commit it. Verified in a scratch clone: all three packages then pass.
- Not committed: this task and the plan's standing rules allow no `.planning` path other than the new catalog and the superseded markers. Nothing was moved or excluded to get round the check.

## Local verification

On `812a14ee` (clean clone, temporary Postgres cluster):

- `mix format --check-formatted` (admin and root): pass.
- `mix verify.support_contract.admin`: bundle matches a fresh build; 1896 tests, 0 failures, 1 excluded.
- Admin coverage floor: 88.6% total, pass.
- Browser, `operator.spec.js -g "password reset"`: 3 passed.
- Motion, design conformance and advisory conformance gates; credo strict (no issues); credo suppressions; static analysis exceptions; append-only evidence: pass.
- `mix verify.mix_tasks`: 92 tests, 0 failures. `mix verify.support_contract.core`: 1 property, 141 tests, 0 failures. Root publish, credo, docs-check, demo-data and trust-runner tests: 279 tests, 0 failures. `bash scripts/verify_brand_docs.sh`: pass (run on the working tree before `30d20f53` was committed).
- `mix verify.ci_lane_contract` at `30d20f53`: 680 tests, 1 failure (deviation 3), 31 excluded; that file at `812a14ee`: 6 tests, 0 failures.
- Not run locally: Dialyzer, inbound lanes, installer lanes, the full root suite, Demo Browser Evidence.

Earlier, on `af92d444` in the main checkout: full admin gate 1896 tests, 0 failures, 1 excluded; password-reset browser 3 passed; `operator.spec.js`, `phase169-journey.spec.js` and `flows.spec.js` 79 passed, 1 failed. The failure is the known local-only "Phase 168 Account scope" test: it failed again alone in the local time zone (UTC expected, EST shown) and passed with `TZ=UTC`. Node evidence contract tests: 42 passed. `structural.spec.js` was not run.

## Environment notes

- Local Postgres on 5432 had 90 of 100 connections in use at the start, so a temporary cluster was made on port 55485. Ecto ignores `PGPORT`, so the early runs used 5432 anyway (test database `mailglass_test`); while one run held 10 connections the server read 100 of 100 for a few minutes. The last runs used the temporary cluster through a one-line port override made only inside scratch clones.
- The temporary cluster and both scratch clones are removed. No database was created on 5432 by this task.
- No Docker command was run. The Storybook server (pid 72242) was left running.

## PR title note for Task 3

The title is `fix(admin):` as the plan says. The branch also holds three `feat(admin):` commits (filters and summary, Quick view cause and next step, outcome explanations), so a `fix` squash proposes a patch release where a `feat` title would propose a minor one. Owner decision before merge.

## CI

Run https://github.com/szTheory/mailglass/actions/runs/46453561620 and the sibling workflows on head `812a14ee`, all checks finished 2026-11-30 about 16:00 UTC: 28 pass, 6 fail, 1 skipped.

| lane | result |
|---|---|
| CI Green | **fail**, blocked on `mix_task_tests`, `support_contract_core`, `core_deterministic_suite` |
| Operator Browser Gate (advisory) | pass |
| Demo Browser Evidence (advisory) | pass |

Failing lanes, one shared cause (the allowlist line above):

- Mix Task Tests: stopped at "Check package allowlists" (its 92 mix task tests passed first). Its next step, the CI lane-contract tests, was therefore skipped in CI; it was run locally.
- Support Contract Core: `Mailglass.Publish.BrandAssetAllowlistTest` in the coverage step (1642 tests, 1 failure). The coverage floor itself was not evaluated.
- Core Deterministic Suite: the same single test (2448 tests, 1 failure).
- Core Full Suite, both schemas (not in CI Green): the same single test.

The same publish tests passed locally with the one line added (279 tests, 0 failures). Support Contract Admin, Design System Conformance, Docs Warnings as Errors, Dialyzer and the other lanes pass.

CI fix cycles used so far: 0 pushes after push (a).

## Next step

1. Get the owner's permission to commit the one line in `.planning/publish/mailglass_admin-files.expected` (an exception to "no `.planning` file except the catalog and superseded markers").
2. Commit it alone (`chore:`), run the pre-push path review, push as repair push (b), and watch CI until CI Green passes; read both advisory lanes again.
3. Then change nothing else in Task 1 and start Task 2. Task 1 is not done before that.

Nothing under `STATE.md`, `ROADMAP.md`, `REQUIREMENTS.md` or `WINDOWS.md` was written by this task. No `.planning` file was committed. Release pull request #325 was not touched. Nothing was published.

## Task 2 run record (started 2026-12-01)

Note: the sections above are stale. Task 1 finished: allowlist line landed in `6494919d`, Ecto lock bump `d2e8f7b0` (owner-approved), CI Green and both advisory lanes pass on `d2e8f7b0`. Judge path: DECLINED (no script/helper/loop).

- Head before capture: `d2e8f7b0a9b4f78eb5122c1cc07dc9b3b9ee572c` (equals PR head and the clone head).
- Review demo project `mailglass-185-review` torn down (containers, 8 volumes seen, network, local image).
- Clone `../mailglass-185-capture`, judge dir `../mailglass-185-judge/run-1`.

- Capture run 1: guarded one-line command (exports COMPOSE_PROJECT_NAME=mailglass-185-after MAILGLASS_DEMO_HTTP_PORT=4025, unset DEMO_BASE_URL, then `test` chain on project, port, base URL and `docker compose config` name, then `node reference/demo_app/assets/catalog/capture-before-catalog.cjs --mode after`), exit 0, advisory journey 7 passed. Log: `../mailglass-185-judge/run-1/driver.log`.
- Catalog id: `after-d2e8f7b-20261202T023907Z` (source git_sha = `d2e8f7b0...`, server started 2026-12-02T02:39:09.879Z). Copied to this checkout, untracked.
- rng_seed: 418217763 (paired: both `before_first`/`after_first` for judge a/b respectively).
- Judge files: `../mailglass-185-judge/{prompt.txt,schema.json}`; replies in `run-1/replies`, discards in `run-1/discarded`.

- Judge run 1: 44 runs, no discards, no replacements (declined path: one Bash call per judge run, replies saved unchanged under `run-1/replies`, verdicts extracted with `jq -e '.structured_output | objects'`; `structured_output` worked together with `--safe-mode --tools Read`). Calibration: all 7 known-bad rejected by both judges, known-good passed by both.
- RED RESULT 1 (gate reject, product defect): `deliveries__northstar__empty-search__375__light` rejected by both judges, both on R-HIER-1 with the same cause: at 375 px the Time window select shows only "Last" ("Last 7 days" cut off), which hides the searched period. Confirmed on the screenshot. Cause: `operator_live.ex` window wrapper `min-w-0 flex-1` let the wrapping filter row squeeze the select. Other 13 scenarios passed (2 of 2).
- Fix (one, for this cause): wrapper class `w-40 shrink-0 md:w-56 md:flex-none` (all classes already in the bundle, `md:flex-none` kept so the bundle bytes stay identical, no superseded marker change). Red-first test `Phase 185 the Time window control keeps its width and wraps instead of shrinking at 375 px` in `operator_live_test.exs` (red then green).

- Fix committed `3ca9ba25` (`fix(admin): keep the Time window control readable at 375 px`). Local: admin gate 1897 tests 0 failures; operator/flows/phase169 browser specs 78 passed, 2 failed only in the local EST time zone, both pass with TZ=UTC (known local-only issue). Push (d) made; PR head = `3ca9ba2577a4d526ebbf9c3a829b9daab9106146`. Red catalog moved to `../mailglass-185-red-catalog` (both copies); the 44 replies stay in `../mailglass-185-judge/run-1/replies`.
- Next: wait CI Green on `3ca9ba25`, `git pull --ff-only` in the clone, recapture (run-2, new id), rejudge all 44 with fresh judges, prior_iterations = first catalog.

- CI on `3ca9ba25`: CI Green pass; Operator Browser Gate pass; Demo Browser Evidence first run FAIL (rerun requested, see below): every case passed, but one case was flaky (first attempt failed, retry passed): `delivery-investigation.spec.js` "password reset flow stories load at their direct links" (an `iframe[id*="detail_typo_bounce"]` theme attribute assertion; Storybook, not touched by this change; passed on `d2e8f7b0`). The lane's own check then refuses any flaky case.
- Capture run 2 (the one allowed rerun), head `3ca9ba2577a4d526ebbf9c3a829b9daab9106146` (clone pulled with `--ff-only`, equals PR head), same guarded one-line command, exit 0, advisory journey pass. Log `run-2/driver.log`.
- Catalog id (run 2): `after-3ca9ba2-20261202T031444Z`, server started 2026-12-02T03:14:46.922Z. The Time window select reads "Last 7 days" in the empty-search screenshot.
- rng_seed (run 2): 726104915 (paired: judge a `before_first`, judge b `after_first`). Fresh judges, replies in `run-2/replies`.

- Judge run 2: 44 runs (fresh judges, same prompt/schema, declined path), then 2 replacement runs for one item. Results: 14 of 14 scenarios passed by both judges (paired items, `before_first`/`after_first`), 7 of 7 known-bad rejected by both judges, known-good passed by both. No scenario was rejected.
- RED RESULT 2 (final, the plan's second red; no third attempt): the catalog test is red on `deliveries__northstar__reset-search__1440__light`. Judges a and b both passed it, but both cited R-STATUS-1 with the quote `button "Failed. Latest: Bounced": "Failed Latest: Bounced"`, which is not a literal substring of the aria sidecar (line 60 is `- 'button "Failed. Latest: Bounced"': "Failed Latest: Bounced"`, a YAML single-quote sits between key and value). A pass with a failed quote is invalid and makes the gate red (it is not dropped; only rejects are). Per the plan, both verdicts were set aside as invalid replies and replaced by fresh judges c and d (same order, same unchanged prompt). Both made the same quote error, so the two-replacement cap per item is reached. Needing a third ends the run (plan rule), so this is the second red. No verdict file was edited; no manifest value was changed to get past it.
- Discarded replies (kept in `../mailglass-185-judge/run-2/discarded`): `deliveries__northstar__reset-search__1440__light.a.{reply.json,verdict.json,err}`, `...b.{reply.json,verdict.json,err}`. The invalid replacement verdicts c and d remain with the red catalog.
- Standing result in plain words: the screen itself drew no reject; the gate is red only because four judges in a row cited a quote that does not match the sidecar text exactly for the desktop search screen. Merging leaves BRADM-07 open under the plan.
- Red catalogs moved out of the repository (nothing red committed): `../mailglass-185-red-catalog/after-d2e8f7b-20261202T023907Z` (run 1, rejected on the 375 px empty search) and `.../after-3ca9ba2-20261202T031444Z` (run 2), each with a `-clone-copy` of the capture clone's copy. The run 2 directory holds the complete review (manifest, 46 verdict files).
- Judge process facts: path = declined (no script, helper or loop; two input files `prompt.txt` and `schema.json` in `../mailglass-185-judge`); `structured_output` worked with `--safe-mode --tools Read`; judge runs total 44 (run 1) + 44 (run 2) + 2 (replacements) = 90, 4 replies discarded.
- Docker: created `mailglass-185-after` (2 containers, network, volumes, image) and removed with `down --volumes --remove-orphans --rmi local`; removed the review project `mailglass-185-review` at the start; nothing retained; `mailglass-demo-demo-1` (`852e705bca43`) and `mailglass-demo-demo_db-1` (`f622e20b9f6f`) unchanged; no prune.
- PR #337 (draft) head `3ca9ba2577a4d526ebbf9c3a829b9daab9106146` = local HEAD. CI Green pass, Operator Browser Gate pass. Demo Browser Evidence (advisory): FAIL on both attempts of run 46798784492: all cases pass but one flaky case, `delivery-investigation.spec.js` "password reset flow stories load at their direct links" (first try: expected `mailglass-light`, received `mailglass-dark` on the Storybook story's theme owner; retry passes). It passed on `d2e8f7b0`; this commit changes only a filter wrapper class, so the cause is probably a timing race in that test, not proven.
- Pushes: (a) `812a14ee`, (b) the allowlist repair and the Ecto lock, (d) `3ca9ba25`. Push (c) was NOT made (no green catalog). Task 3 not started; PR still draft; nothing merged; local checkout left with 34 commits ahead of main.
- Cleanup left for Task 3: directories `../mailglass-185-clean`, `../mailglass-185-capture`, `../mailglass-185-judge`, `../mailglass-185-red-catalog`.

## Task 2 resumed: owner exception and green catalog (2026-12-02)

- Owner decision "option A" (2026-12-02): a ONE-TIME exception to the two-replacement cap and the no-third-attempt rule, for `deliveries__northstar__reset-search__1440__light` only. Recorded in 185-UAT.md (dated line "Judge cap exception").
- Judges e and f (fresh, same order after_only, same schema, declined path, one Bash call each, `claude -p --safe-mode --tools Read --model sonnet`, empty temp dir with only image-1.png, aria.yml, rubric.md). Prompt difference: `../mailglass-185-judge/prompt-exception.txt` = `prompt.txt` plus exactly one added line, "Copy any quoted aria text exactly as written, including YAML single-quote characters." Both passed; every quote of both is a literal substring of the sidecar (e quoted `button "Failed. Latest: Bounced"`, f quoted the sidecar line with its single quotes). Replies: `run-2/replies/<id>.{e,f}.reply.json`.
- Manifest: the verdict entries for that item now name e and f (replacing a/b; the invalid c and d verdict files were moved out of the catalog to `../mailglass-185-judge/run-2/discarded`, with the a/b discards already there). Exception detail is recorded as a second `prior_iterations` entry (`catalog_id` = this catalog, `rejected` = that scenario id), the only shape the closed schema allows. No verdict edited by hand; all other verdicts untouched.
- Judge runs in total: 44 (run 1) + 44 (run 2) + 2 (c, d) + 2 (e, f) = 92; invalid replies set aside: a, b, c, d for the one item.
- Catalog tests (after_catalog_manifest_test.exs, before_catalog_manifest_test.exs, --warnings-as-errors): 109 tests, 0 failures; `after-catalog after-3ca9ba2-20261202T031444Z: LIVE`. No superseded.json; manifest source git_sha = `3ca9ba2577a4d526ebbf9c3a829b9daab9106146` = the head before the catalog commit.
- Catalog committed as `72e24bbc` (`docs: add the password-reset after-catalog and its review`, 80 files, all inside the catalog directory). Push (c) made; PR #337 head = `72e24bbcaac345b468c500601b5c19bcfe866bc6`. Red-catalog copies remain in `../mailglass-185-red-catalog` (the run 2 one is now the committed catalog; the run 1 red one stays).
- CI on `72e24bbc` (2026-12-02): CI Green pass; Operator Browser Gate pass; Demo Browser Evidence pass (the flaky Storybook theme test did not recur, no rerun needed). The flaky test is logged as item 7 in `deferred-items.md`, not fixed here.
- Docker: no `mailglass-185-after` containers or volumes remain; the owner's `mailglass-demo` project untouched. `../mailglass-185-clean`, `-capture`, `-judge` and `-red-catalog` left for Task 3.
- This supersedes "RED RESULT 2" above for the outcome: the gate is green under the exception. Task 3 is not started; PR still draft.

## Self-Check: PASSED

Commits `76fa24db`, `af92d444`, `3702aae3`, `30d20f53` and `812a14ee` are ancestors of HEAD; HEAD equals the pull request head; no product, test or reference file is uncommitted. This check covers the record only: Task 1 is not done while CI Green fails.
