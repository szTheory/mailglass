---
phase: 186-read-model-core-and-truth-fixes
reviewed: 2026-12-10T00:00:00Z
depth: standard
files_reviewed: 14
files_reviewed_list:
  - lib/mailglass.ex
  - lib/mailglass/operator/deliveries.ex
  - lib/mailglass/operator/delivery_absence.ex
  - lib/mailglass/outbound.ex
  - dev/mix/tasks/mailglass.dev.explain_absence.ex
  - test/support/absence_fixtures.ex
  - test/mailglass/components/mail_client_defenses_test.exs
  - test/mailglass/dev/explain_absence_decision_test.exs
  - test/mailglass/explain_186_artifact_contract_test.exs
  - test/mailglass/operator/deliveries_projection_test.exs
  - test/mailglass/operator/delivery_absence_contract_test.exs
  - test/mailglass/operator/delivery_absence_test.exs
  - test/mailglass/outbound_moduledoc_contract_test.exs
  - test/mailglass/schema_isolation_integration_test.exs
findings:
  critical: 0
  warning: 2
  info: 4
  total: 6
status: issues_found
---

# Phase 186: Code Review Report

**Depth:** standard
**Status:** issues_found

## Summary

The core read model (`DeliveryAbsence`) is sound against the CLAUDE.md rules. Every query filters on `tenant_id` explicitly and then also calls `Tenancy.scope/2`. It performs reads only. It takes time from `Mailglass.Clock`. It returns only counts, timestamps and ids, with no recipient or other PII, and it emits no telemetry. Database errors raise, and nothing is swallowed. The Boundary export is added and `deliveries.ex` gains only the `dispatched_at` projection field. I traced the `last_event_at >= dispatched_at` invariant that the index-bound comment relies on, through `Persistence` and `Projector`. It holds, because `last_event_at` only advances monotonically. The problems are in the dev measurement task and the test that depends on its artifact. I found no critical issues.

## Warnings

### WR-01: `parse_filter_stats/1` mixes a summed `removed` with the `rows` of a single node

**File:** `dev/mix/tasks/mailglass.dev.explain_absence.ex:89-119`
**Issue:** `removed` is the sum of every `Rows Removed by Filter` line in the plan. `rows` comes only from the nearest node above the first such line. For plans with more than one filtered node, such as a Parallel Seq Scan plus a Gather, or a BitmapAnd, the ratio `removed / (removed + rows)` is computed over inconsistent populations. That can push the ratio past or below the 0.5 threshold and flip the V07 index decision. The caveat in the report concedes per-loop figures but not this mismatch. The decision rule is mechanical and gates a schema decision, so this matters.
**Fix:** Parse per node, pairing each `Rows Removed by Filter` line with the `rows=` of the node it belongs to. Compute the ratio from the filtered node with the largest `removed`, or sum both `rows` and `removed` over the same set of nodes. Add a unit test with a two-node plan.

### WR-02: Artifact contract test is coupled to a `.planning` path and a hard-coded database name

**File:** `test/mailglass/explain_186_artifact_contract_test.exs:3-10, 57-60`
**Issue:** The test reads `.planning/research/...` relative to the cwd. It also hard-codes `mailglass_test_explain_186` in the Cleanup regex. A `--keep-db` run, or a different `MIX_TEST_PARTITION`, makes the test fail. Archiving the milestone moves the file, and this repo has hit that before (see the archive path-coupling memory). The `.planning/milestones/**` wildcard only partly covers this. In a clean checkout where `.planning` is absent, `assert [path | _]` raises a MatchError instead of reporting the missing artifact.
**Fix:** Use `Path.expand(".planning/...", File.cwd!())`. Loosen the Cleanup regex to `mailglass_test_explain_\w+`. Fail with an explicit "artifact missing" message. Make sure the archive step keeps the path resolvable.

## Info

### IN-01: Unreachable and dead code in the dev task

**File:** `dev/mix/tasks/mailglass.dev.explain_absence.ex:136-139`
**Issue:** `decide/1` never returns `{:error, _}`, so `exit_status/1`'s error and fallback clauses are not reachable from `run/1`. They are exercised only by the unit test.
**Fix:** Drop the unused clauses, or wire real failure results through them.

### IN-02: `Date.utc_today/0` in the report bypasses `Mailglass.Clock`

**File:** `dev/mix/tasks/mailglass.dev.explain_absence.ex:466`
**Issue:** It reads the clock directly, which the project convention discourages. This is dev tooling, so the impact is low.
**Fix:** Use `Mailglass.Clock.utc_now() |> DateTime.to_date()`.

### IN-03: A failed report write or cleanup leaves the scratch database behind

**File:** `dev/mix/tasks/mailglass.dev.explain_absence.ex:210-223`
**Issue:** The report is written before `drop_and_verify!`. If `File.write!` or the drop raises, a database holding 1.2M rows remains. The first write also lacks the Cleanup line. `--rows` and `--noise-rows` are not validated, so a non-positive value yields a degenerate seed.
**Fix:** Wrap the measurement and write steps in `try ... after` that drops the database unless `--keep-db` is set. Validate the numeric options as positive.

### IN-04: `DeliveryAbsence` silently falls back on malformed input

**File:** `lib/mailglass/operator/delivery_absence.ex:168-172, 194-195`
**Issue:** A non-`DateTime` `:as_of` is silently replaced by `Clock.utc_now()`. The count and sample queries run as separate statements, so `sample_ids` can disagree with `count` under concurrent writes. `normalize_filters/1` raises FunctionClauseError for input that is neither a map nor a keyword list.
**Fix:** Raise ArgumentError on a present but invalid `:as_of`. Document the two-query semantics in the moduledoc. Add an explicit error clause to `normalize_filters/1`.

---

_Reviewed: 2026-12-10_
_Reviewer: Claude (gsd-code-reviewer)_
_Depth: standard_

## Fix status

- WR-01: fixed. `parse_filter_stats/1` pairs removed and rows per node and uses the node with the largest removal; multi-node unit test added. The stored EXPLAIN-186.md plans each hold one filtered node, so the recorded decision (skip, ratio 0.23) is unchanged and the artifact stays valid. The 1M-row gate was not rerun.
- WR-02: fixed. The artifact contract test resolves paths from the project root, flunks with a clear message when the artifact is missing, and matches any `mailglass_test_explain_*` database in the Cleanup line.
- IN-02: fixed with WR-01. IN-01, IN-03 and IN-04 were not in scope.
