---
phase: 186-read-model-core-and-truth-fixes
plan: 04
subsystem: operator-read-model
tags: [explain, postgres, index-decision, dev-tooling]
requires: [186-01]
provides:
  - mix mailglass.dev.explain_absence gate task with a unit-tested decision rule
  - EXPLAIN-186.md evidence at 1M rows with the V07 decision (skip)
  - artifact contract test with teeth
affects: []
tech-stack:
  patterns: [dev Mix task with self-verified scratch DB drop, mechanical decision rule]
key-files:
  created:
    - dev/mix/tasks/mailglass.dev.explain_absence.ex
    - test/mailglass/dev/explain_absence_decision_test.exs
    - test/mailglass/explain_186_artifact_contract_test.exs
    - .planning/research/v2.12-delivery-absence/EXPLAIN-186.md
decisions:
  - "V07 decision: skip. Worst-scenario candidate p50 117.11 ms (<= 250 ms), removal ratio 0.23 (<= 0.5). No migration shipped, no todo written."
metrics:
  tasks: 2
  files: 4
status: complete
actuals:
  tasks: 2
  commits: 4
plan_head_before: ad703e4082f6fcc1f92f3219f41a9afcf146f902
plan_head_after: 5fcea95d
---

# Phase 186 Plan 04: EXPLAIN gate and V07 decision Summary

A dev Mix task seeded 1,000,040 tenant-a rows (1,200,040 total) on Postgres 14.17, ran EXPLAIN ANALYZE and five timed runs on the four production queries in two shapes, and recorded V07 decision: skip.

## Measurements (Postgres 14.17 local; CI uses 16, so indicative)

| Scenario | Candidate count warm p50 | Removed vs returned | Stuck-queued count p50 |
|---|---|---|---|
| A (365 days) | 11.54 ms | 4,464 vs 14,900 | 52.41 ms |
| B (30 days) | 117.11 ms | 17,816 vs 60,107 (ratio 0.23) | 59.80 ms |

The stuck-queued query filters nearly all its index hits away (ratio 1.00); informational only, a partial index on status queued is a later option. Rule: add only if p50 > 250 ms or filter ratio > 0.5; neither tripped.

## Cleanup

The scratch database `mailglass_test_explain_186` was dropped by the task, which then queried `pg_database` on a separate connection and wrote `Cleanup: dropped mailglass_test_explain_186; pg_database count after drop: 0`. Independently re-checked afterwards: no `%explain%` database remains. This is local self-attested evidence, not CI-attested. No Docker objects were created.

## Commits

- 5338d83c chore(dev): gate task
- c82b0613 test(186-04): decision rule unit tests
- b3eaf04a docs(186-04): EXPLAIN-186.md evidence
- 5fcea95d test(186-04): artifact contract test

## Deviations from Plan

None - plan executed as written. The per-plan commit ledger file was not present, so `plan_head_before` is the HEAD at plan start (`ad703e40`, the 186-03 summary commit). No migration, `@current_version`, suite_floor or test_helper change (guards verified against PHASE_BASE). `.planning/state.json` was dirty and left unstaged.

## Known Stubs

None.

## Self-Check: PASSED

All four files exist; commits 5338d83c, c82b0613, b3eaf04a, 5fcea95d are on main; 13 tests pass; format, dev and test compile with warnings-as-errors, and credo --strict are clean.
