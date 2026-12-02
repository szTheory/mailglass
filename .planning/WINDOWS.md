---
schema_version: 1
open_count: 12
waived_count: 9
fixed_count: 31
total_count: 52
last_updated: 2026-11-22T17:59:19.384Z
---

# Broken Windows Ledger

> Cross-phase defect register. With `workflow.windows_enforce` enabled, `/gsd-ship` blocks while `open_count > 0`.
> Waive with `gsd-tools windows waive <id> "<reason>"` (reason required).
> Mark fixed with `gsd-tools windows fixed <id>`.

| id | phase | kind | file | line | description | status | reason | recorded_at | resolved_at |
|----|-------|------|------|------|-------------|--------|--------|-------------|-------------|
| 1 | 143 | deviation | test/mailglass/upgrade_v2_schema_migration_test.exs | 214 | Pre-existing 'down reverses the move' test failure on the mailglass schema axis (Class-A-adjacent restoration defect, confirmed on parent commit before 143-06's migration) — deferred to plan 143-07 | fixed |  | 2026-07-30T00:59:47.000Z | 2026-07-30T01:48:58.587Z |
| 2 | 143 | lint-warning | test/mailglass/migration_test.exs |  | redefining module Mailglass.TestRepo.Migrations.* warnings abort --warnings-as-errors runs after successful execution (pre-existing, both migration_test.exs and upgrade_v2_schema_migration_test.exs already in plan 143-07's files_modified) | fixed |  | 2026-07-30T00:59:47.064Z | 2026-07-30T01:48:58.722Z |
| 3 | 143 | deviation | test/mailglass/schema_isolation_immutability_test.exs | 213 | Pre-existing 'migrating down against prefix mailglass succeeds' failure on the mailglass axis — same Ecto.Migrator.down/4 bookkeeping-ambiguity root cause as the upgrade_v2_schema_migration_test.exs down-test fixed in 143-07, but the prefix:"public" fix does not transfer here (PrefixedWrapperMigration's create table(prefix:"mailglass") DSL macros raise Ecto.MigrationError when the outer migrator prefix differs); needs prefix: Mailglass.Config.schema() instead, deferred to a follow-up | fixed |  | 2026-07-30T01:49:09.727Z | 2026-07-30T05:09:01.520Z |
| 4 | 143 | deviation | test/mailglass/persistence_integration_test.exs | 228 | migrated_version() == 0 on the mailglass axis (reproduces standalone) — Mailglass.Migrations.Postgres.migrated_version/1 hardcodes @default_prefix "public" (lib/mailglass/migrations/postgres.ex:8), a lib-level default unrelated to Sandbox-ownership Class A/B/C; needs prefix: Mailglass.Config.schema() threaded through, out of this plan's test-only files_modified scope | fixed |  | 2026-07-30T02:20:04.900Z | 2026-07-30T03:36:44.010Z |
| 5 | 143 | deviation | test/mailglass/upgrade/v0_2_test.exs |  | Pre-existing Rewrite.Error: no source found failures (Igniter/Rewrite generator test-fixture subsystem, unrelated to Sandbox ownership) — reproduces standalone, last touched at commits b3acce29/750e5eda long before Phase 143; also affects test/mix/tasks/mailglass.gen.mailable_test.exs | fixed |  | 2026-07-30T02:20:05.006Z | 2026-07-30T03:36:44.079Z |
| 6 | 143 | deviation | test/mailglass/properties/webhook_signature_failure_test.exs | 75 | Transient SandboxOwnership.LeakError on the mailglass-axis full-suite run only (not reproducible standalone, 2/2 clean isolated runs) — same benign settle-delay-under-heavy-pool-churn class 143-05 fixed for webhook_idempotency_convergence_test.exs via widened settle_attempts/interval_ms; this property may need the same widened window if it recurs. Class C/D-17 territory (143-04/05/08), not this plan's Class A/B scope | waived | No recurrence across the v2.8 full-suite and PR matrices; retain as historical transient evidence and reopen only if the LeakError recurs. | 2026-07-30T02:31:56.233Z | 2026-09-19T14:05:44.121Z |
| 7 | 143 | deviation | test/mailglass/schema_isolation_immutability_test.exs | 217 | SUPERSEDES id 3's suggested fix: prefix: Mailglass.Config.schema() ("mailglass") for the outer Ecto.Migrator up/4+down/4 calls was implemented and empirically reproduces a genuine ~20s+ Postgres lock deadlock in do_lock_for_migrations (not just a failed assertion) — Ecto's own schema_migrations bookkeeping table then lives inside the very 'mailglass' schema this test's down/0 drops via DROP SCHEMA...RESTRICT, and the migration body's DROP runs before Migrator's own bookkeeping DELETE, so RESTRICT never sees an empty schema. Reverted to original code (clean, non-hanging failure). Real fix needs either bypassing Ecto.Migrator's public API (call the private Ecto.Migration.Runner.run/8 directly) or a Rule-4 architectural change to how the shipped Vxx migration modules thread :prefix through create table(...) DSL calls — both out of test-only scope. See 143-07-SUMMARY.md Orchestrator-directed gap closure section for full evidence. | fixed |  | 2026-07-30T03:37:03.181Z | 2026-07-30T05:09:01.453Z |
| 8 | 143 | unrun-verify | .github/workflows/advisory-matrix.yml |  | 143-10: no post-change advisory-matrix.yml dispatch with MAILGLASS_SUITE_FLOOR live (process constraints forbid dispatch); the 1.19/OTP 28 legs now enforce floors measured on the 1.18 legs and have never executed on this branch | fixed | Closed 2026-07-31: advisory-matrix.yml ran on main with MAILGLASS_SUITE_FLOOR live; the 1.19/OTP 28 legs executed for the first time and passed with the floor enforced (run 30635221221: executed 1623 >= floor 1576). See 143-MAIN-GREEN-EVIDENCE.md. | 2026-07-30T18:46:50.738Z | 2026-07-31T14:05:00.000Z |
| 9 | 143 | unrun-verify | .github/workflows/advisory-matrix.yml |  | 143-11: no push/dispatch run confirming the post-rename runtime job names (research assumption A5); process constraints forbid dispatch. Owned by 143-12's promotion checkpoint. | fixed | Closed 2026-07-31: post-rename runtime job names confirmed on main runs 30607136165 (schedule) and 30635221221 (push) — 'Core Full Suite (...)' and 'Core Full Suite Next Toolchain Advisory (...)' both reported as expected. A5 confirmed. | 2026-07-30T19:20:38.246Z | 2026-07-31T14:05:00.000Z |
| 10 | 143 | unmet-truth | test/mailglass/compliance/unsubscribe_test.exs | 29 | 143-12 Finding B: setup on_exit restores via Application.put_all_env, which CANNOT remove the :tenancy key the test adds (lines 103/216) — leaking a tenancy resolver whose scope/2 applies as: :scoped globally. Causes nondeterministic Ecto.Query.CompileError in SupportSummary/schema_isolation tests (observed CI run 30571989203, seed 590679, mailglass leg). Sibling unsubscribe_property_test.exs:52 already carries the explicit delete_env fix. Blocks HARNESS-04 promotion: the lane proposed for publish-veto fails nondeterministically. | fixed |  | 2026-07-30T19:58:33.370Z | 2026-07-30T21:11:14.430Z |
| 11 | 143 | unrun-verify | .planning/phases/143-test-harness-truth/143-PROMOTION-CHECKPOINT.md |  | 143-12 conditions 3 and 4 NOT RUN: no tag-shaped-ref workflow_dispatch of advisory-matrix.yml and no gate-self-test.yml deliberate-failure probe against the renamed Core Full Suite lane. Process constraints forbid pushing and triggering Actions. Verbatim dispatch commands recorded in 143-PROBE-EVIDENCE.md and the checkpoint. | fixed | Closed 2026-07-31: condition 3 run on a tag-shaped ref (both gating legs green, tag deleted); condition 4 probe observed both gating legs FAILURE on the injected regression (run 30599206217). Recorded in 143-PROBE-EVIDENCE.md, including that the probe was manual because gate-self-test.yml cannot trigger CI on a GITHUB_TOKEN-opened PR. | 2026-07-30T19:58:41.893Z | 2026-07-31T14:05:00.000Z |
| 12 | 143 | unmet-truth | test/support/suite_truth_formatter.ex | 239 | SuiteTruthFormatter.async_false?/1 is DEAD CODE: it reads %ExUnit.TestModule{}.tags[:async], but that field is %{} for every module on Elixir 1.19.5 (verified by dumping the struct live at :module_finished; the module's own __ex_unit__/0 also returns tags: %{}). The expression is therefore nil == false, i.e. false, on every boundary — so ALL FOUR module-boundary probes (Class A baseline_missing, Class B config_schema_drift, Class C pool_mode_leaked, and the :cannot_verify paths) have NEVER executed, and the ledger's '0 record(s)' has never meant anything. 143-MECHANISM.md section 7 attributed the quiet ledger to the boundary-only observation window; that explanation is incomplete — the probes were not observing a narrow window, they were not observing at all. async-ness IS available from %ExUnit.Test{}.tags[:async] at :test_started/:test_finished. Fixing it locally (learn per-module from test events; report :unknown as :cannot_verify) made the real suite report 103 module-boundary violations on the public axis at seed 590679: 88 app_env_drift, 13 cannot_verify, 2 pool_mode_leaked. NOT SHIPPED in the app-env gap closure: resurrecting it turns ~15 unrelated pre-existing Class A/C defects into gating-lane violations under MAILGLASS_SUITE_FLOOR=1 and needs its own plan with per-defect mutation proofs. | waived | Confirmed substantive pre-v2.8 harness debt requiring a dedicated future phase; fixing it would activate broad pre-existing violations outside the 17-requirement milestone. | 2026-07-30T21:11:45.856Z | 2026-09-19T14:05:44.238Z |
| 13 | 143 | unmet-truth | test/support/suite_floor.ex | 787 | SuiteFloor reports formatter_violations=0 from a DEAD formatter. SuiteTruthFormatter's own unit tests call handle_cast({:suite_finished, ...}) directly with synthetic quiet state, which writes %{signature_tally: %{}, violations: []} to the shared :persistent_term key. The moduledoc argues this is safe because the live formatter's :suite_finished write always comes last — true only while the formatter survives the run. Observed live: when probe_baseline_tables/2 raised (DBConnection.ConnectionError propagating out of baseline_tally), the GenServer died mid-suite, never reached :suite_finished, and SuiteFloor read the unit tests' synthetic snapshot and printed 'already_shared=0, formatter_violations=0' plus '0 violation(s)' — a green report from an instrument that had crashed. read_formatter_tally/0's :unavailable -> :cannot_verify path cannot fire because the key is always populated by the unit tests. Needs a liveness/run-identity marker in the snapshot, not just its presence. | waived | Confirmed substantive pre-v2.8 harness-liveness debt requiring a dedicated future phase; not safe to patch as milestone cleanup. | 2026-07-30T21:11:45.918Z | 2026-09-19T14:05:44.354Z |
| 14 | 143 | unmet-truth | test/mailglass/webhook/providers/ses/cert_cache_test.exs |  | Two REAL Class C sandbox-ownership leaks are live and invisible today, surfaced only by locally fixing SuiteTruthFormatter's dead async gate (see the async_false?/1 entry): Mailglass.Webhook.Providers.SES.CertCacheTest leaves the pool in {:shared, pid} at its module boundary, and Mailglass.UpgradeV2SchemaGenerationTest does too (Mailglass.Outbound.DeliverManyTest was separately observed leaving it in :auto). HARNESS-01's ':already_shared count is exactly zero' passes vacuously alongside these because the tally counts raised failures, not leaked pool modes, and the probe that would have named them never ran. | waived | Confirmed real sandbox-leak debt coupled to the formatter repair in window 12; defer together to a dedicated harness-truth phase. | 2026-07-30T21:11:45.979Z | 2026-09-19T14:05:44.474Z |
| 15 | 143 | unmet-truth | test/support/data_case.ex |  | Application env is mutated concurrently by async: true modules, so no whole-env restore can be installed in the shared case templates today. Adding SandboxOwnership.with_app_env!(:mailglass) to DataCase/MailerCase/WebhookCase was tried and reverted: its verification raised for Mailglass.ComplianceTest and Mailglass.Operator.TimelineTest with NO key added or removed (a VALUE differed), i.e. a concurrent writer moved the env between one module's restore and its verify. Root cause is the pre-existing policy violation, not the seam: compliance_test.exs (:tracking, :compliance) and clock_test.exs (:clock) are async: true while mutating env the code under test reads, which this repo's own async policy (D-11 reason 2) already forbids. Phase 143 may not change any file's async: value, so both use per-key fetch_env/delete_env restores instead and the case templates remain unguarded. | waived | Confirmed concurrent application-env policy debt; requires coordinated async/test ownership changes outside v2.8 scope. | 2026-07-30T21:11:46.041Z | 2026-09-19T14:05:44.588Z |
| 16 | 143 | unmet-truth | config/test.exs | 19 | config :mailglass, tenancy: is pinned to Mailglass.Tenancy.SingleTenant at boot, but mid-suite the key holds nil. Found when a mechanism-test precondition asserting get_env(:mailglass, :tenancy) != nil failed inside the full suite while passing standalone. Origin is the presence-blind restore chain: once any module leaves :tenancy absent or nil, every later 'prior_tenancy = get_env(...); put_env(..., prior_tenancy)' site propagates the nil forward. Benign today only because Mailglass.Tenancy.resolver/0 maps nil back to SingleTenant; it is still undetected global-state drift on a key config/test.exs pins, and it is what makes any get_env-with-default read of :tenancy resolve to nil instead of its default. | waived | Confirmed tenancy env drift coupled to window 15; defer to the same dedicated harness-truth phase. | 2026-07-30T21:11:46.106Z | 2026-09-19T14:05:44.705Z |
| 17 | 143 | unrun-verify | .github/workflows/publish-hex.yml |  | gate-ci-green's advisory-matrix dispatch-and-poll has never executed on a real release SHA; only a live release (or plan 143-14's rehearsal) can confirm the tag-ref dispatch, the shared 30-minute deadline, and the fan-out settle behave as designed | waived | Requires a real release SHA; v2.8 explicitly will not initiate a release to manufacture verification. Reopen at the next independently wanted release. | 2026-07-31T15:09:13.616Z | 2026-09-19T14:05:44.821Z |
| 18 | 143 | lint-warning | test/support/suite_floor.ex |  | SuiteFloor executed_nudge fires on the gating toolchain: 1630 executed vs pinned floor 1575 on the mailglass axis, 55 above the 40-test nudge margin. Advisory only, halts nothing. Already over margin on main before this plan (run 30635221221 showed 1623 vs 1576). Re-pinning must be measured from a real CI run per 143-10's protocol, not locally | waived | Advisory-only suite-floor rebaseline requires its own measured CI protocol; defer rather than mix threshold maintenance into v2.8 closeout. | 2026-07-31T15:09:13.698Z | 2026-09-19T14:05:44.937Z |
| 19 | 157 | deviation | lib/mailglass/suppression_store/ecto.ex | 205 | Nil stream bulk predicate bug auto-fixed during Plan 157-07. | fixed |  | 2026-08-17T09:01:29.628Z | 2026-09-19T14:03:49.160Z |
| 20 | 162 | unrun-verify | test/scripts/release_trigger_recovery_test.exs |  | Complete release-trigger recovery test file exceeded the interactive runner window before final completion. | fixed |  | 2026-08-24T20:37:02.538Z | 2026-09-19T14:05:44.006Z |
| 21 | 164 | unrun-verify | test/mailglass/docs_contract_test.exs |  | mix ci.fast blocked by pre-existing formatting drift in Phase 164-03 contract test | fixed |  | 2026-08-26T21:23:27.723Z | 2026-08-26T21:30:58.688Z |
| 22 | 164 | unrun-verify | test/mailglass/publish/maintaining_release_gate_contract_test.exs |  | mix ci.fast blocked by pre-existing formatting drift in Phase 164-02 contract test | fixed |  | 2026-08-26T21:23:27.812Z | 2026-08-26T21:30:58.767Z |
| 23 | 164 | deviation | scripts/validate_repository_truth.exs |  | Split ledger audit reads from authenticated authority while preserving canonical Git index observations | fixed |  | 2026-09-10T04:21:02.342Z | 2026-09-10T04:21:28.803Z |
| 24 | 164 | deviation | scripts/mailglass_finalize_phase_loader.mjs |  | Reject numbered-looking malformed Phase 164 PLAN/SUMMARY paths before Bash dispatch | fixed |  | 2026-09-10T20:52:58.085Z | 2026-09-10T20:54:22.768Z |
| 25 | 164 | deviation | scripts/validate_repository_truth.exs |  | Limit plan-derived repository truth inventory to completed plans | fixed |  | 2026-09-10T20:52:58.175Z | 2026-09-10T20:54:22.869Z |
| 26 | 164 | deviation | scripts/validate_repository_truth.exs |  | Added canonical dispositions for approved installation artifacts discovered by the complete validator | fixed |  | 2026-09-10T21:41:18.734Z | 2026-09-10T21:41:39.071Z |
| 27 | 164 | deviation | dev/toolchain/Dockerfile |  | Completed pinned toolchain dependencies required by lifecycle verification | fixed |  | 2026-09-10T21:41:18.836Z | 2026-09-10T21:41:39.164Z |
| 28 | 164 | deviation | test/scripts/phase_164_closeout_test.exs |  | Removed obsolete execution tests for the retired project extension authority | fixed |  | 2026-09-10T21:41:18.939Z | 2026-09-10T21:41:39.255Z |
| 29 | 164 | deviation | test/scripts/phase_164_closeout_test.exs |  | Replaced BSD-only stat assertions with portable File.Stat mode checks | fixed |  | 2026-09-10T21:41:19.032Z | 2026-09-10T21:41:39.344Z |
| 30 | 164 | deviation | test/support/suite_floor.ex |  | Registered the controlled-host exclusion in the fail-closed SuiteFloor allowlist and its source contract | fixed |  | 2026-09-10T23:57:08.787Z | 2026-09-10T23:58:55.094Z |
| 31 | 164 | deviation | config/test_exceptions.exs | 156 | Corrected the stale docs-contract skip line pointer required by the repository-only CI lane | fixed |  | 2026-09-10T23:57:08.869Z | 2026-09-10T23:58:55.180Z |
| 32 | 164 | deviation | .planning/phases/164-repository-truth-reconciliation-and-closeout/164-28-PLAN.md |  | Task 2's literal make-toolchain suite requires controlled-host Node and gh identities absent from the repository-only container; the pinned local suite, CI lane, and installed-boundary alias passed separately. | fixed |  | 2026-09-11T01:33:22.220Z | 2026-09-11T01:33:48.251Z |
| 33 | 164 | deviation | .planning/phases/164-repository-truth-reconciliation-and-closeout/164-TRUTH-DISPOSITION.tsv |  | Plan 164-29 test/test_helper.exs became discoverable after summary activation and required exact-one ledger row M-34 | fixed |  | 2026-09-11T03:15:47.707Z | 2026-09-11T03:17:22.972Z |
| 34 | 164 | deviation | test/scripts/phase_164_closeout_test.exs |  | Consolidated argv, environment, and remote-relation assertions to preserve the five-test repository-attack contract | fixed |  | 2026-09-12T03:12:39.474Z | 2026-09-12T03:14:01.534Z |
| 35 | 165 | deviation | test/support/suite_floor.ex | 249 | Extended installed-boundary exclusion compatibility contracts for Phase 165 | fixed |  | 2026-09-13T16:27:17.139Z | 2026-09-13T16:27:42.458Z |
| 36 | 165 | deviation | .planning/STATE.md |  | state.update-progress undercounted completed predecessor phases and duplicated decision prefixes required normalization | fixed |  | 2026-09-13T18:29:48.613Z | 2026-09-13T18:30:03.302Z |
| 37 | 168 | unmet-truth | mailglass_admin/lib/mailglass_admin/components.ex |  | Responsive Health page has 1px/164px document overflow at 320px/768px from the existing invisible stat-card tooltip; correct in overview/stat-card styling work. | fixed |  | 2026-10-07T19:07:23.109Z | 2026-10-07T19:27:18.127Z |
| 38 | 168 | deviation | mailglass_admin/lib/mailglass_admin/inbound/records_list.ex | 83 | Removed synthetic stale observation time and used truthful stale copy with refresh guidance. | fixed |  | 2026-10-07T20:14:05.678Z | 2026-10-07T20:24:36.618Z |
| 39 | 168 | unrun-verify | .planning/phases/168-shared-workspace-and-usable-baseline/168-BASELINE.md |  | Live OS appearance transition, reduced-motion behavior, transient error/pending feedback, and missing icon/font fallback were not directly emulated; focused tests cover semantics and long-copy behavior. | fixed |  | 2026-10-07T20:14:05.766Z | 2026-10-07T20:24:36.719Z |
| 40 | 169 | deviation | mailglass_admin/lib/mailglass_admin/operator_live.ex |  | Full-detail Back action retained the selected Delivery and reopened Quick view; explicit return now clears the selection while preserving list context. | open |  | 2026-10-08T00:33:40.535Z |  |
| 41 | 169 | deviation | mailglass_admin/lib/mailglass_admin/operator_live.ex |  | Exact Delivery LiveView read initially used the wrong arity; it now passes Account and Delivery ID. | open |  | 2026-10-08T00:33:40.627Z |  |
| 42 | 169 | deviation | mailglass_admin/lib/mailglass_admin/operator_live.ex |  | Invalid selection and read failures could resemble an empty Account; distinct non-disclosing and retry states now preserve query truth. | open |  | 2026-10-08T00:33:40.722Z |  |
| 43 | 169 | deviation | mailglass_admin/test/support/operator_fixtures.ex |  | Timeline browser fixtures use a valid Event UUID and database-required timestamp values. | open |  | 2026-10-08T01:23:39.478Z |  |
| 44 | 169 | deviation | mailglass_admin/lib/mailglass_admin/operator_live.ex |  | Health active-suppression count and historical suppressed-Event destination are labeled as separate populations. | open |  | 2026-10-08T01:23:39.597Z |  |
| 45 | 169 | deviation | mailglass_admin/lib/mailglass_admin/operator/replay_modal.ex | 141 | Changed the replay panel to an explicit 42rem max width with bounded internal scrolling after the 320px browser check found max-w-2xl rendered at 48px. | open |  | 2026-10-08T02:02:40.851Z |  |
| 46 | 169 | deviation | mailglass_admin/e2e/flows.spec.js | 1115 | Updated replay browser expectations for the contracted close label and the next enabled focus target after a consumed review. | open |  | 2026-10-08T02:02:40.936Z |  |
| 47 | 168 | deviation | mailglass_admin/e2e/flows.spec.js | 614 | Rendered spacing probe uses the deterministic Inbound quick-view error icon instead of the deliveries orientation icon; both validate the in-scope mt-xs utility. | waived | Accepted test-target adjustment: the Inbound quick-view icon is a deterministic rendered in-scope mt-xs sample for the operator-side computed margin criterion. | 2026-10-08T23:31:45.710Z | 2026-10-08T23:31:52.647Z |
| 48 | 171 | skipped-test | mailglass_admin/test/mailglass_admin/voice_test.exs | 128 | Pre-existing LiveReload subscription log test remains tagged skip until persistent_term-gated logging lands. | open |  | 2026-10-09T13:38:40.425Z |  |
| 49 | 184 | unrun-verify | .planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-35-PLAN.md |  | Plan184-35 Task 2 frozen offline admission was withheld because Task 1 halted after the two-cycle cap; no reservation was claimed. | open |  | 2026-11-22T16:56:36.034Z |  |
| 50 | 184 | unrun-verify | .planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-35-PLAN.md |  | Plan184-35 Task 3 candidate route was withheld because fresh candidate-free offline admission was never reached. | open |  | 2026-11-22T16:56:36.151Z |  |
| 51 | 184 | unrun-verify | .planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-36-PLAN.md |  | Plan184-36 frozen cheap checks, independent source review, seal, offline suite, and candidate-free admission were withheld after the reservation worker stopped at asdf-current-nodejs. | open |  | 2026-11-22T17:59:15.437Z |  |
| 52 | 184 | unrun-verify | .planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-36-PLAN.md |  | Plan184-36 candidate Admin/docs browser evidence, external concurrent-render check, hosted CI, and isolated preview were withheld because fresh candidate-free admission was not reached. | open |  | 2026-11-22T17:59:19.384Z |  |

````json
[
  {
    "id": 1,
    "kind": "deviation",
    "phase": "143",
    "file": "test/mailglass/upgrade_v2_schema_migration_test.exs",
    "line": 214,
    "description": "Pre-existing 'down reverses the move' test failure on the mailglass schema axis (Class-A-adjacent restoration defect, confirmed on parent commit before 143-06's migration) — deferred to plan 143-07",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-07-30T00:59:47.000Z",
    "resolved_at": "2026-07-30T01:48:58.587Z"
  },
  {
    "id": 2,
    "kind": "lint-warning",
    "phase": "143",
    "file": "test/mailglass/migration_test.exs",
    "line": null,
    "description": "redefining module Mailglass.TestRepo.Migrations.* warnings abort --warnings-as-errors runs after successful execution (pre-existing, both migration_test.exs and upgrade_v2_schema_migration_test.exs already in plan 143-07's files_modified)",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-07-30T00:59:47.064Z",
    "resolved_at": "2026-07-30T01:48:58.722Z"
  },
  {
    "id": 3,
    "kind": "deviation",
    "phase": "143",
    "file": "test/mailglass/schema_isolation_immutability_test.exs",
    "line": 213,
    "description": "Pre-existing 'migrating down against prefix mailglass succeeds' failure on the mailglass axis — same Ecto.Migrator.down/4 bookkeeping-ambiguity root cause as the upgrade_v2_schema_migration_test.exs down-test fixed in 143-07, but the prefix:\"public\" fix does not transfer here (PrefixedWrapperMigration's create table(prefix:\"mailglass\") DSL macros raise Ecto.MigrationError when the outer migrator prefix differs); needs prefix: Mailglass.Config.schema() instead, deferred to a follow-up",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-07-30T01:49:09.727Z",
    "resolved_at": "2026-07-30T05:09:01.520Z"
  },
  {
    "id": 4,
    "kind": "deviation",
    "phase": "143",
    "file": "test/mailglass/persistence_integration_test.exs",
    "line": 228,
    "description": "migrated_version() == 0 on the mailglass axis (reproduces standalone) — Mailglass.Migrations.Postgres.migrated_version/1 hardcodes @default_prefix \"public\" (lib/mailglass/migrations/postgres.ex:8), a lib-level default unrelated to Sandbox-ownership Class A/B/C; needs prefix: Mailglass.Config.schema() threaded through, out of this plan's test-only files_modified scope",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-07-30T02:20:04.900Z",
    "resolved_at": "2026-07-30T03:36:44.010Z"
  },
  {
    "id": 5,
    "kind": "deviation",
    "phase": "143",
    "file": "test/mailglass/upgrade/v0_2_test.exs",
    "line": null,
    "description": "Pre-existing Rewrite.Error: no source found failures (Igniter/Rewrite generator test-fixture subsystem, unrelated to Sandbox ownership) — reproduces standalone, last touched at commits b3acce29/750e5eda long before Phase 143; also affects test/mix/tasks/mailglass.gen.mailable_test.exs",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-07-30T02:20:05.006Z",
    "resolved_at": "2026-07-30T03:36:44.079Z"
  },
  {
    "id": 6,
    "kind": "deviation",
    "phase": "143",
    "file": "test/mailglass/properties/webhook_signature_failure_test.exs",
    "line": 75,
    "description": "Transient SandboxOwnership.LeakError on the mailglass-axis full-suite run only (not reproducible standalone, 2/2 clean isolated runs) — same benign settle-delay-under-heavy-pool-churn class 143-05 fixed for webhook_idempotency_convergence_test.exs via widened settle_attempts/interval_ms; this property may need the same widened window if it recurs. Class C/D-17 territory (143-04/05/08), not this plan's Class A/B scope",
    "status": "waived",
    "reason": "No recurrence across the v2.8 full-suite and PR matrices; retain as historical transient evidence and reopen only if the LeakError recurs.",
    "recorded_at": "2026-07-30T02:31:56.233Z",
    "resolved_at": "2026-09-19T14:05:44.121Z"
  },
  {
    "id": 7,
    "kind": "deviation",
    "phase": "143",
    "file": "test/mailglass/schema_isolation_immutability_test.exs",
    "line": 217,
    "description": "SUPERSEDES id 3's suggested fix: prefix: Mailglass.Config.schema() (\"mailglass\") for the outer Ecto.Migrator up/4+down/4 calls was implemented and empirically reproduces a genuine ~20s+ Postgres lock deadlock in do_lock_for_migrations (not just a failed assertion) — Ecto's own schema_migrations bookkeeping table then lives inside the very 'mailglass' schema this test's down/0 drops via DROP SCHEMA...RESTRICT, and the migration body's DROP runs before Migrator's own bookkeeping DELETE, so RESTRICT never sees an empty schema. Reverted to original code (clean, non-hanging failure). Real fix needs either bypassing Ecto.Migrator's public API (call the private Ecto.Migration.Runner.run/8 directly) or a Rule-4 architectural change to how the shipped Vxx migration modules thread :prefix through create table(...) DSL calls — both out of test-only scope. See 143-07-SUMMARY.md Orchestrator-directed gap closure section for full evidence.",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-07-30T03:37:03.181Z",
    "resolved_at": "2026-07-30T05:09:01.453Z"
  },
  {
    "id": 8,
    "kind": "unrun-verify",
    "phase": "143",
    "file": ".github/workflows/advisory-matrix.yml",
    "line": null,
    "description": "143-10: no post-change advisory-matrix.yml dispatch with MAILGLASS_SUITE_FLOOR live (process constraints forbid dispatch); the 1.19/OTP 28 legs now enforce floors measured on the 1.18 legs and have never executed on this branch",
    "status": "fixed",
    "reason": "Closed 2026-07-31: advisory-matrix.yml ran on main with MAILGLASS_SUITE_FLOOR live; the 1.19/OTP 28 legs executed for the first time and passed with the floor enforced (run 30635221221: executed 1623 >= floor 1576). See 143-MAIN-GREEN-EVIDENCE.md.",
    "recorded_at": "2026-07-30T18:46:50.738Z",
    "resolved_at": "2026-07-31T14:05:00.000Z"
  },
  {
    "id": 9,
    "kind": "unrun-verify",
    "phase": "143",
    "file": ".github/workflows/advisory-matrix.yml",
    "line": null,
    "description": "143-11: no push/dispatch run confirming the post-rename runtime job names (research assumption A5); process constraints forbid dispatch. Owned by 143-12's promotion checkpoint.",
    "status": "fixed",
    "reason": "Closed 2026-07-31: post-rename runtime job names confirmed on main runs 30607136165 (schedule) and 30635221221 (push) — 'Core Full Suite (...)' and 'Core Full Suite Next Toolchain Advisory (...)' both reported as expected. A5 confirmed.",
    "recorded_at": "2026-07-30T19:20:38.246Z",
    "resolved_at": "2026-07-31T14:05:00.000Z"
  },
  {
    "id": 10,
    "kind": "unmet-truth",
    "phase": "143",
    "file": "test/mailglass/compliance/unsubscribe_test.exs",
    "line": 29,
    "description": "143-12 Finding B: setup on_exit restores via Application.put_all_env, which CANNOT remove the :tenancy key the test adds (lines 103/216) — leaking a tenancy resolver whose scope/2 applies as: :scoped globally. Causes nondeterministic Ecto.Query.CompileError in SupportSummary/schema_isolation tests (observed CI run 30571989203, seed 590679, mailglass leg). Sibling unsubscribe_property_test.exs:52 already carries the explicit delete_env fix. Blocks HARNESS-04 promotion: the lane proposed for publish-veto fails nondeterministically.",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-07-30T19:58:33.370Z",
    "resolved_at": "2026-07-30T21:11:14.430Z"
  },
  {
    "id": 11,
    "kind": "unrun-verify",
    "phase": "143",
    "file": ".planning/phases/143-test-harness-truth/143-PROMOTION-CHECKPOINT.md",
    "line": null,
    "description": "143-12 conditions 3 and 4 NOT RUN: no tag-shaped-ref workflow_dispatch of advisory-matrix.yml and no gate-self-test.yml deliberate-failure probe against the renamed Core Full Suite lane. Process constraints forbid pushing and triggering Actions. Verbatim dispatch commands recorded in 143-PROBE-EVIDENCE.md and the checkpoint.",
    "status": "fixed",
    "reason": "Closed 2026-07-31: condition 3 run on a tag-shaped ref (both gating legs green, tag deleted); condition 4 probe observed both gating legs FAILURE on the injected regression (run 30599206217). Recorded in 143-PROBE-EVIDENCE.md, including that the probe was manual because gate-self-test.yml cannot trigger CI on a GITHUB_TOKEN-opened PR.",
    "recorded_at": "2026-07-30T19:58:41.893Z",
    "resolved_at": "2026-07-31T14:05:00.000Z"
  },
  {
    "id": 12,
    "kind": "unmet-truth",
    "phase": "143",
    "file": "test/support/suite_truth_formatter.ex",
    "line": 239,
    "description": "SuiteTruthFormatter.async_false?/1 is DEAD CODE: it reads %ExUnit.TestModule{}.tags[:async], but that field is %{} for every module on Elixir 1.19.5 (verified by dumping the struct live at :module_finished; the module's own __ex_unit__/0 also returns tags: %{}). The expression is therefore nil == false, i.e. false, on every boundary — so ALL FOUR module-boundary probes (Class A baseline_missing, Class B config_schema_drift, Class C pool_mode_leaked, and the :cannot_verify paths) have NEVER executed, and the ledger's '0 record(s)' has never meant anything. 143-MECHANISM.md section 7 attributed the quiet ledger to the boundary-only observation window; that explanation is incomplete — the probes were not observing a narrow window, they were not observing at all. async-ness IS available from %ExUnit.Test{}.tags[:async] at :test_started/:test_finished. Fixing it locally (learn per-module from test events; report :unknown as :cannot_verify) made the real suite report 103 module-boundary violations on the public axis at seed 590679: 88 app_env_drift, 13 cannot_verify, 2 pool_mode_leaked. NOT SHIPPED in the app-env gap closure: resurrecting it turns ~15 unrelated pre-existing Class A/C defects into gating-lane violations under MAILGLASS_SUITE_FLOOR=1 and needs its own plan with per-defect mutation proofs.",
    "status": "waived",
    "reason": "Confirmed substantive pre-v2.8 harness debt requiring a dedicated future phase; fixing it would activate broad pre-existing violations outside the 17-requirement milestone.",
    "recorded_at": "2026-07-30T21:11:45.856Z",
    "resolved_at": "2026-09-19T14:05:44.238Z"
  },
  {
    "id": 13,
    "kind": "unmet-truth",
    "phase": "143",
    "file": "test/support/suite_floor.ex",
    "line": 787,
    "description": "SuiteFloor reports formatter_violations=0 from a DEAD formatter. SuiteTruthFormatter's own unit tests call handle_cast({:suite_finished, ...}) directly with synthetic quiet state, which writes %{signature_tally: %{}, violations: []} to the shared :persistent_term key. The moduledoc argues this is safe because the live formatter's :suite_finished write always comes last — true only while the formatter survives the run. Observed live: when probe_baseline_tables/2 raised (DBConnection.ConnectionError propagating out of baseline_tally), the GenServer died mid-suite, never reached :suite_finished, and SuiteFloor read the unit tests' synthetic snapshot and printed 'already_shared=0, formatter_violations=0' plus '0 violation(s)' — a green report from an instrument that had crashed. read_formatter_tally/0's :unavailable -> :cannot_verify path cannot fire because the key is always populated by the unit tests. Needs a liveness/run-identity marker in the snapshot, not just its presence.",
    "status": "waived",
    "reason": "Confirmed substantive pre-v2.8 harness-liveness debt requiring a dedicated future phase; not safe to patch as milestone cleanup.",
    "recorded_at": "2026-07-30T21:11:45.918Z",
    "resolved_at": "2026-09-19T14:05:44.354Z"
  },
  {
    "id": 14,
    "kind": "unmet-truth",
    "phase": "143",
    "file": "test/mailglass/webhook/providers/ses/cert_cache_test.exs",
    "line": null,
    "description": "Two REAL Class C sandbox-ownership leaks are live and invisible today, surfaced only by locally fixing SuiteTruthFormatter's dead async gate (see the async_false?/1 entry): Mailglass.Webhook.Providers.SES.CertCacheTest leaves the pool in {:shared, pid} at its module boundary, and Mailglass.UpgradeV2SchemaGenerationTest does too (Mailglass.Outbound.DeliverManyTest was separately observed leaving it in :auto). HARNESS-01's ':already_shared count is exactly zero' passes vacuously alongside these because the tally counts raised failures, not leaked pool modes, and the probe that would have named them never ran.",
    "status": "waived",
    "reason": "Confirmed real sandbox-leak debt coupled to the formatter repair in window 12; defer together to a dedicated harness-truth phase.",
    "recorded_at": "2026-07-30T21:11:45.979Z",
    "resolved_at": "2026-09-19T14:05:44.474Z"
  },
  {
    "id": 15,
    "kind": "unmet-truth",
    "phase": "143",
    "file": "test/support/data_case.ex",
    "line": null,
    "description": "Application env is mutated concurrently by async: true modules, so no whole-env restore can be installed in the shared case templates today. Adding SandboxOwnership.with_app_env!(:mailglass) to DataCase/MailerCase/WebhookCase was tried and reverted: its verification raised for Mailglass.ComplianceTest and Mailglass.Operator.TimelineTest with NO key added or removed (a VALUE differed), i.e. a concurrent writer moved the env between one module's restore and its verify. Root cause is the pre-existing policy violation, not the seam: compliance_test.exs (:tracking, :compliance) and clock_test.exs (:clock) are async: true while mutating env the code under test reads, which this repo's own async policy (D-11 reason 2) already forbids. Phase 143 may not change any file's async: value, so both use per-key fetch_env/delete_env restores instead and the case templates remain unguarded.",
    "status": "waived",
    "reason": "Confirmed concurrent application-env policy debt; requires coordinated async/test ownership changes outside v2.8 scope.",
    "recorded_at": "2026-07-30T21:11:46.041Z",
    "resolved_at": "2026-09-19T14:05:44.588Z"
  },
  {
    "id": 16,
    "kind": "unmet-truth",
    "phase": "143",
    "file": "config/test.exs",
    "line": 19,
    "description": "config :mailglass, tenancy: is pinned to Mailglass.Tenancy.SingleTenant at boot, but mid-suite the key holds nil. Found when a mechanism-test precondition asserting get_env(:mailglass, :tenancy) != nil failed inside the full suite while passing standalone. Origin is the presence-blind restore chain: once any module leaves :tenancy absent or nil, every later 'prior_tenancy = get_env(...); put_env(..., prior_tenancy)' site propagates the nil forward. Benign today only because Mailglass.Tenancy.resolver/0 maps nil back to SingleTenant; it is still undetected global-state drift on a key config/test.exs pins, and it is what makes any get_env-with-default read of :tenancy resolve to nil instead of its default.",
    "status": "waived",
    "reason": "Confirmed tenancy env drift coupled to window 15; defer to the same dedicated harness-truth phase.",
    "recorded_at": "2026-07-30T21:11:46.106Z",
    "resolved_at": "2026-09-19T14:05:44.705Z"
  },
  {
    "id": 17,
    "kind": "unrun-verify",
    "phase": "143",
    "file": ".github/workflows/publish-hex.yml",
    "line": null,
    "description": "gate-ci-green's advisory-matrix dispatch-and-poll has never executed on a real release SHA; only a live release (or plan 143-14's rehearsal) can confirm the tag-ref dispatch, the shared 30-minute deadline, and the fan-out settle behave as designed",
    "status": "waived",
    "reason": "Requires a real release SHA; v2.8 explicitly will not initiate a release to manufacture verification. Reopen at the next independently wanted release.",
    "recorded_at": "2026-07-31T15:09:13.616Z",
    "resolved_at": "2026-09-19T14:05:44.821Z"
  },
  {
    "id": 18,
    "kind": "lint-warning",
    "phase": "143",
    "file": "test/support/suite_floor.ex",
    "line": null,
    "description": "SuiteFloor executed_nudge fires on the gating toolchain: 1630 executed vs pinned floor 1575 on the mailglass axis, 55 above the 40-test nudge margin. Advisory only, halts nothing. Already over margin on main before this plan (run 30635221221 showed 1623 vs 1576). Re-pinning must be measured from a real CI run per 143-10's protocol, not locally",
    "status": "waived",
    "reason": "Advisory-only suite-floor rebaseline requires its own measured CI protocol; defer rather than mix threshold maintenance into v2.8 closeout.",
    "recorded_at": "2026-07-31T15:09:13.698Z",
    "resolved_at": "2026-09-19T14:05:44.937Z"
  },
  {
    "id": 19,
    "kind": "deviation",
    "phase": "157",
    "file": "lib/mailglass/suppression_store/ecto.ex",
    "line": 205,
    "description": "Nil stream bulk predicate bug auto-fixed during Plan 157-07.",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-08-17T09:01:29.628Z",
    "resolved_at": "2026-09-19T14:03:49.160Z"
  },
  {
    "id": 20,
    "kind": "unrun-verify",
    "phase": "162",
    "file": "test/scripts/release_trigger_recovery_test.exs",
    "line": null,
    "description": "Complete release-trigger recovery test file exceeded the interactive runner window before final completion.",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-08-24T20:37:02.538Z",
    "resolved_at": "2026-09-19T14:05:44.006Z"
  },
  {
    "id": 21,
    "kind": "unrun-verify",
    "phase": "164",
    "file": "test/mailglass/docs_contract_test.exs",
    "line": null,
    "description": "mix ci.fast blocked by pre-existing formatting drift in Phase 164-03 contract test",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-08-26T21:23:27.723Z",
    "resolved_at": "2026-08-26T21:30:58.688Z"
  },
  {
    "id": 22,
    "kind": "unrun-verify",
    "phase": "164",
    "file": "test/mailglass/publish/maintaining_release_gate_contract_test.exs",
    "line": null,
    "description": "mix ci.fast blocked by pre-existing formatting drift in Phase 164-02 contract test",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-08-26T21:23:27.812Z",
    "resolved_at": "2026-08-26T21:30:58.767Z"
  },
  {
    "id": 23,
    "kind": "deviation",
    "phase": "164",
    "file": "scripts/validate_repository_truth.exs",
    "line": null,
    "description": "Split ledger audit reads from authenticated authority while preserving canonical Git index observations",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-09-10T04:21:02.342Z",
    "resolved_at": "2026-09-10T04:21:28.803Z"
  },
  {
    "id": 24,
    "kind": "deviation",
    "phase": "164",
    "file": "scripts/mailglass_finalize_phase_loader.mjs",
    "line": null,
    "description": "Reject numbered-looking malformed Phase 164 PLAN/SUMMARY paths before Bash dispatch",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-09-10T20:52:58.085Z",
    "resolved_at": "2026-09-10T20:54:22.768Z"
  },
  {
    "id": 25,
    "kind": "deviation",
    "phase": "164",
    "file": "scripts/validate_repository_truth.exs",
    "line": null,
    "description": "Limit plan-derived repository truth inventory to completed plans",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-09-10T20:52:58.175Z",
    "resolved_at": "2026-09-10T20:54:22.869Z"
  },
  {
    "id": 26,
    "kind": "deviation",
    "phase": "164",
    "file": "scripts/validate_repository_truth.exs",
    "line": null,
    "description": "Added canonical dispositions for approved installation artifacts discovered by the complete validator",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-09-10T21:41:18.734Z",
    "resolved_at": "2026-09-10T21:41:39.071Z"
  },
  {
    "id": 27,
    "kind": "deviation",
    "phase": "164",
    "file": "dev/toolchain/Dockerfile",
    "line": null,
    "description": "Completed pinned toolchain dependencies required by lifecycle verification",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-09-10T21:41:18.836Z",
    "resolved_at": "2026-09-10T21:41:39.164Z"
  },
  {
    "id": 28,
    "kind": "deviation",
    "phase": "164",
    "file": "test/scripts/phase_164_closeout_test.exs",
    "line": null,
    "description": "Removed obsolete execution tests for the retired project extension authority",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-09-10T21:41:18.939Z",
    "resolved_at": "2026-09-10T21:41:39.255Z"
  },
  {
    "id": 29,
    "kind": "deviation",
    "phase": "164",
    "file": "test/scripts/phase_164_closeout_test.exs",
    "line": null,
    "description": "Replaced BSD-only stat assertions with portable File.Stat mode checks",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-09-10T21:41:19.032Z",
    "resolved_at": "2026-09-10T21:41:39.344Z"
  },
  {
    "id": 30,
    "kind": "deviation",
    "phase": "164",
    "file": "test/support/suite_floor.ex",
    "line": null,
    "description": "Registered the controlled-host exclusion in the fail-closed SuiteFloor allowlist and its source contract",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-09-10T23:57:08.787Z",
    "resolved_at": "2026-09-10T23:58:55.094Z"
  },
  {
    "id": 31,
    "kind": "deviation",
    "phase": "164",
    "file": "config/test_exceptions.exs",
    "line": 156,
    "description": "Corrected the stale docs-contract skip line pointer required by the repository-only CI lane",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-09-10T23:57:08.869Z",
    "resolved_at": "2026-09-10T23:58:55.180Z"
  },
  {
    "id": 32,
    "kind": "deviation",
    "phase": "164",
    "file": ".planning/phases/164-repository-truth-reconciliation-and-closeout/164-28-PLAN.md",
    "line": null,
    "description": "Task 2's literal make-toolchain suite requires controlled-host Node and gh identities absent from the repository-only container; the pinned local suite, CI lane, and installed-boundary alias passed separately.",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-09-11T01:33:22.220Z",
    "resolved_at": "2026-09-11T01:33:48.251Z"
  },
  {
    "id": 33,
    "kind": "deviation",
    "phase": "164",
    "file": ".planning/phases/164-repository-truth-reconciliation-and-closeout/164-TRUTH-DISPOSITION.tsv",
    "line": null,
    "description": "Plan 164-29 test/test_helper.exs became discoverable after summary activation and required exact-one ledger row M-34",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-09-11T03:15:47.707Z",
    "resolved_at": "2026-09-11T03:17:22.972Z"
  },
  {
    "id": 34,
    "kind": "deviation",
    "phase": "164",
    "file": "test/scripts/phase_164_closeout_test.exs",
    "line": null,
    "description": "Consolidated argv, environment, and remote-relation assertions to preserve the five-test repository-attack contract",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-09-12T03:12:39.474Z",
    "resolved_at": "2026-09-12T03:14:01.534Z"
  },
  {
    "id": 35,
    "kind": "deviation",
    "phase": "165",
    "file": "test/support/suite_floor.ex",
    "line": 249,
    "description": "Extended installed-boundary exclusion compatibility contracts for Phase 165",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-09-13T16:27:17.139Z",
    "resolved_at": "2026-09-13T16:27:42.458Z"
  },
  {
    "id": 36,
    "kind": "deviation",
    "phase": "165",
    "file": ".planning/STATE.md",
    "line": null,
    "description": "state.update-progress undercounted completed predecessor phases and duplicated decision prefixes required normalization",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-09-13T18:29:48.613Z",
    "resolved_at": "2026-09-13T18:30:03.302Z"
  },
  {
    "id": 37,
    "kind": "unmet-truth",
    "phase": "168",
    "file": "mailglass_admin/lib/mailglass_admin/components.ex",
    "line": null,
    "description": "Responsive Health page has 1px/164px document overflow at 320px/768px from the existing invisible stat-card tooltip; correct in overview/stat-card styling work.",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-10-07T19:07:23.109Z",
    "resolved_at": "2026-10-07T19:27:18.127Z",
    "milestone": "v2.9"
  },
  {
    "id": 38,
    "kind": "deviation",
    "phase": "168",
    "file": "mailglass_admin/lib/mailglass_admin/inbound/records_list.ex",
    "line": 83,
    "description": "Removed synthetic stale observation time and used truthful stale copy with refresh guidance.",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-10-07T20:14:05.678Z",
    "resolved_at": "2026-10-07T20:24:36.618Z",
    "milestone": "v2.9"
  },
  {
    "id": 39,
    "kind": "unrun-verify",
    "phase": "168",
    "file": ".planning/phases/168-shared-workspace-and-usable-baseline/168-BASELINE.md",
    "line": null,
    "description": "Live OS appearance transition, reduced-motion behavior, transient error/pending feedback, and missing icon/font fallback were not directly emulated; focused tests cover semantics and long-copy behavior.",
    "status": "fixed",
    "reason": "",
    "recorded_at": "2026-10-07T20:14:05.766Z",
    "resolved_at": "2026-10-07T20:24:36.719Z",
    "milestone": "v2.9"
  },
  {
    "id": 40,
    "kind": "deviation",
    "phase": "169",
    "file": "mailglass_admin/lib/mailglass_admin/operator_live.ex",
    "line": null,
    "description": "Full-detail Back action retained the selected Delivery and reopened Quick view; explicit return now clears the selection while preserving list context.",
    "status": "open",
    "reason": "",
    "recorded_at": "2026-10-08T00:33:40.535Z",
    "resolved_at": null,
    "milestone": "v2.9"
  },
  {
    "id": 41,
    "kind": "deviation",
    "phase": "169",
    "file": "mailglass_admin/lib/mailglass_admin/operator_live.ex",
    "line": null,
    "description": "Exact Delivery LiveView read initially used the wrong arity; it now passes Account and Delivery ID.",
    "status": "open",
    "reason": "",
    "recorded_at": "2026-10-08T00:33:40.627Z",
    "resolved_at": null,
    "milestone": "v2.9"
  },
  {
    "id": 42,
    "kind": "deviation",
    "phase": "169",
    "file": "mailglass_admin/lib/mailglass_admin/operator_live.ex",
    "line": null,
    "description": "Invalid selection and read failures could resemble an empty Account; distinct non-disclosing and retry states now preserve query truth.",
    "status": "open",
    "reason": "",
    "recorded_at": "2026-10-08T00:33:40.722Z",
    "resolved_at": null,
    "milestone": "v2.9"
  },
  {
    "id": 43,
    "kind": "deviation",
    "phase": "169",
    "file": "mailglass_admin/test/support/operator_fixtures.ex",
    "line": null,
    "description": "Timeline browser fixtures use a valid Event UUID and database-required timestamp values.",
    "status": "open",
    "reason": "",
    "recorded_at": "2026-10-08T01:23:39.478Z",
    "resolved_at": null,
    "milestone": "v2.9"
  },
  {
    "id": 44,
    "kind": "deviation",
    "phase": "169",
    "file": "mailglass_admin/lib/mailglass_admin/operator_live.ex",
    "line": null,
    "description": "Health active-suppression count and historical suppressed-Event destination are labeled as separate populations.",
    "status": "open",
    "reason": "",
    "recorded_at": "2026-10-08T01:23:39.597Z",
    "resolved_at": null,
    "milestone": "v2.9"
  },
  {
    "id": 45,
    "kind": "deviation",
    "phase": "169",
    "file": "mailglass_admin/lib/mailglass_admin/operator/replay_modal.ex",
    "line": 141,
    "description": "Changed the replay panel to an explicit 42rem max width with bounded internal scrolling after the 320px browser check found max-w-2xl rendered at 48px.",
    "status": "open",
    "reason": "",
    "recorded_at": "2026-10-08T02:02:40.851Z",
    "resolved_at": null,
    "milestone": "v2.9"
  },
  {
    "id": 46,
    "kind": "deviation",
    "phase": "169",
    "file": "mailglass_admin/e2e/flows.spec.js",
    "line": 1115,
    "description": "Updated replay browser expectations for the contracted close label and the next enabled focus target after a consumed review.",
    "status": "open",
    "reason": "",
    "recorded_at": "2026-10-08T02:02:40.936Z",
    "resolved_at": null,
    "milestone": "v2.9"
  },
  {
    "id": 47,
    "kind": "deviation",
    "phase": "168",
    "file": "mailglass_admin/e2e/flows.spec.js",
    "line": 614,
    "description": "Rendered spacing probe uses the deterministic Inbound quick-view error icon instead of the deliveries orientation icon; both validate the in-scope mt-xs utility.",
    "status": "waived",
    "reason": "Accepted test-target adjustment: the Inbound quick-view icon is a deterministic rendered in-scope mt-xs sample for the operator-side computed margin criterion.",
    "recorded_at": "2026-10-08T23:31:45.710Z",
    "resolved_at": "2026-10-08T23:31:52.647Z",
    "milestone": "v2.9"
  },
  {
    "id": 48,
    "kind": "skipped-test",
    "phase": "171",
    "file": "mailglass_admin/test/mailglass_admin/voice_test.exs",
    "line": 128,
    "description": "Pre-existing LiveReload subscription log test remains tagged skip until persistent_term-gated logging lands.",
    "status": "open",
    "reason": "",
    "recorded_at": "2026-10-09T13:38:40.425Z",
    "resolved_at": null,
    "milestone": "v2.9"
  },
  {
    "id": 49,
    "kind": "unrun-verify",
    "phase": "184",
    "file": ".planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-35-PLAN.md",
    "line": null,
    "description": "Plan184-35 Task 2 frozen offline admission was withheld because Task 1 halted after the two-cycle cap; no reservation was claimed.",
    "status": "open",
    "reason": "",
    "recorded_at": "2026-11-22T16:56:36.034Z",
    "resolved_at": null,
    "milestone": "v2.11"
  },
  {
    "id": 50,
    "kind": "unrun-verify",
    "phase": "184",
    "file": ".planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-35-PLAN.md",
    "line": null,
    "description": "Plan184-35 Task 3 candidate route was withheld because fresh candidate-free offline admission was never reached.",
    "status": "open",
    "reason": "",
    "recorded_at": "2026-11-22T16:56:36.151Z",
    "resolved_at": null,
    "milestone": "v2.11"
  },
  {
    "id": 51,
    "kind": "unrun-verify",
    "phase": "184",
    "file": ".planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-36-PLAN.md",
    "line": null,
    "description": "Plan184-36 frozen cheap checks, independent source review, seal, offline suite, and candidate-free admission were withheld after the reservation worker stopped at asdf-current-nodejs.",
    "status": "open",
    "reason": "",
    "recorded_at": "2026-11-22T17:59:15.437Z",
    "resolved_at": null,
    "milestone": "v2.11"
  },
  {
    "id": 52,
    "kind": "unrun-verify",
    "phase": "184",
    "file": ".planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-36-PLAN.md",
    "line": null,
    "description": "Plan184-36 candidate Admin/docs browser evidence, external concurrent-render check, hosted CI, and isolated preview were withheld because fresh candidate-free admission was not reached.",
    "status": "open",
    "reason": "",
    "recorded_at": "2026-11-22T17:59:19.384Z",
    "resolved_at": null,
    "milestone": "v2.11"
  }
]
````
