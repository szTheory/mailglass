---
phase: 187-verdict-semantics-and-baseline
plan: 01
subsystem: operator-read-model
tags: [ecto, postgres, verdict, absence, tenancy]
requires: [186-01]
provides:
  - Mailglass.Operator.DeliveryAbsence.verdict/2, verdicts/0, verdict_reasons/0, verdict_defaults/0
  - Mailglass.Operator.DeliveryAbsence.Verdict (run/2 guarded reads, pure decide/2)
  - bounded reads: confirmation_observed?/2, read_dispatch_baseline/1, read_recent_dispatches/1, read_unconfirmed_count/1, read_judged_dispatches/1, explain_verdict_queries/1, observation_context/1
  - AbsenceFixtures.insert_many!/2 and daily_traffic!/3
affects: [187-02, 187-03, 187-04]
status: complete
actuals:
  tokens: 13500
  tasks: 3
  commits: 5
plan_head_before: 6d89bdb134f7d828b18bbbac2700944b978cf34b
plan_head_after: dd84ae7fedb8646ffe424f22692ccd47eea7039b
tech-stack:
  added: []
  patterns: [pure decision table behind a single guarded read gather, rule chain of nil-or-tuple functions]
key-files:
  created:
    - lib/mailglass/operator/delivery_absence/verdict.ex
    - test/mailglass/operator/delivery_absence_verdict_test.exs
    - test/mailglass/operator/delivery_absence_reads_test.exs
    - test/mailglass/operator/delivery_absence_unavailable_test.exs
  modified:
    - lib/mailglass/operator/delivery_absence.ex
    - test/support/absence_fixtures.ex
    - test/mailglass/operator/delivery_absence_contract_test.exs
key-decisions:
  - "Decision table is a chain of small rule functions returning nil or {verdict, reason}, ending in a raising clause (credo complexity limit forced the split from one cond)"
  - "Rule (a) of stalled measures candidates and judged over the 168h read-model lookback; the 72h window is the recency window"
requirements-completed: [ABSV-02, ABSV-03, ABSV-04, ABSV-05]
---

# Phase 187 Plan 01: Verdict function, bounded reads and the :unavailable guard Summary

`DeliveryAbsence.verdict/2` returns one of seven closed verdicts per tenant from a pure decision table over six bounded, tenant-scoped reads; any read failure becomes `:unavailable` and the 500-sent, never-confirmed GetFluent shape is `:unconfirmable`, never `:stalled`.

## Tasks

| Task | Commits |
|---|---|
| 1 Tracer: reads, verdict module, fixtures | 2b526116 (test fixtures), af82e549 (feat verdict and reads), 5bcac029 (test tracer) |
| 2 Read-level tests | f7419c6e |
| 3 Unavailable guard and contract scanner | dd84ae7f |

## Results

- `mix test test/mailglass/operator test/mailglass/outbound_moduledoc_contract_test.exs test/mailglass/stability_contract_test.exs test/mailglass/schema_isolation_integration_test.exs --seed 0`: 197 tests, 0 failures.
- `mix compile --warnings-as-errors`, `mix format --check-formatted`, `mix credo --strict` on the lib files, `mix mailglass.stability.check`: green.
- PHASE_BASE guard (no migration, suite_floor or test_helper change): exit 0.
- Unavailable test: six legs times eight failure modes (runtime raise, DBConnection error, Postgrex error, exit, throw, error tuple, bad value, nil) plus a healthy control proving a swallowed failure would read `:confirmed_flowing`.
- The NUL-byte tenant id is rejected by Postgres as `Postgrex.Error` (SQLSTATE 22021, character_not_in_repertoire) on the first leg; the plan's assumption held.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] Credo complexity on the decision table**
- **Found during:** Task 1 credo run
- **Issue:** single `cond` rule function scored cyclomatic complexity 25 (max 17).
- **Fix:** split into `insufficient/2`, `silent/1`, `unconfirmable/2`, `stalled/2`, `quiet/2`, `flowing/2`, chained with `||` and a final raise. Order, first-match-wins and the three explicit quiet clauses are preserved; the hole is still reachable with `confirmed_recent: :maybe`.
- **Files modified:** lib/mailglass/operator/delivery_absence/verdict.ex

**2. [Plan wording] Recent counts use Ecto `filter/2` instead of a raw fragment**
- `count(*) FILTER (WHERE ...)` is produced by `filter(count(d.id), d.dispatched_at >= ^short_start)`; same SQL, no raw fragment. Baseline day bucketing still uses `fragment("?::date", ...)`.

**3. Commit ordering**
- Fixtures were committed first (`test:`), then the lib (`feat:`), then the tracer test, so no commit contains an unfinished dependency.

No other deviations; the plan's assumptions about NUL byte and exception shapes were verified empirically.

## Known Stubs

None.

## Threat Flags

None. New reads are tenant-scoped through `Tenancy.scope/2`, time-bounded, 5 s client timeout; evidence holds counts, dates and booleans only.

## Self-Check: PASSED

Created files and all five commits (2b526116, af82e549, 5bcac029, f7419c6e, dd84ae7f) verified present.
